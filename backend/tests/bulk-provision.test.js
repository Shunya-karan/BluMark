import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

const repo = vi.hoisted(() => ({
  findActiveInstitutionById: vi.fn(), findActiveClassById: vi.fn(),
  countProfilesInInstitution: vi.fn(), findProfileByEmail: vi.fn(),
  findLoginCredential: vi.fn(), createProfileWithCredential: vi.fn(),
}));
const mail = vi.hoisted(() => ({ sendActivationEmail: vi.fn() }));
vi.mock("../src/modules/auth/auth.repository.js", async (original) => ({ ...await original(), ...repo }));
vi.mock("../src/config/email.js", async (original) => ({ ...await original(), ...mail }));

const admin = { id: "admin-a", institutionId: "institution-a", role: "INSTITUTION_ADMIN" };
const student = { role: "STUDENT", fullName: "Example Student", email: "student@example.invalid", studentNumber: "S001" };
let provisionUsers;
beforeAll(async () => {
  vi.stubEnv("DATABASE_URL", "postgresql://isolated:isolated@127.0.0.1:1/blumark");
  ({ provisionUsers } = await import("../src/modules/auth/auth.service.js"));
});
afterAll(() => vi.unstubAllEnvs());
beforeEach(() => {
  vi.resetAllMocks();
  repo.findActiveInstitutionById.mockResolvedValue({ id: admin.institutionId });
  repo.findActiveClassById.mockImplementation(async (id, institution) =>
    id === "class-a" && institution === "institution-a" ? { id } : null);
  repo.countProfilesInInstitution.mockResolvedValue(0);
  repo.createProfileWithCredential.mockImplementation(async ({ profileId, input }) => ({ id: profileId, role: input.role }));
});

describe("bulk provisioning service with a mocked repository", () => {
  it("rejects wrong roles before a repository call", async () => {
    await expect(provisionUsers({ ...admin, role: "TEACHER" }, [student], { bulk: true, classId: "class-a" }))
      .rejects.toMatchObject({ statusCode: 403 });
    expect(repo.findActiveInstitutionById).not.toHaveBeenCalled();
  });
  it("requires a class and rejects a class outside the administrator institution", async () => {
    await expect(provisionUsers(admin, [student], { bulk: true })).rejects.toMatchObject({ statusCode: 422 });
    await expect(provisionUsers(admin, [student], { bulk: true, classId: "class-b" })).rejects.toMatchObject({ statusCode: 404 });
    expect(repo.findActiveClassById).toHaveBeenCalledWith("class-b", "institution-a");
    expect(repo.createProfileWithCredential).not.toHaveBeenCalled();
  });
  it("passes tenant and class to the transaction boundary and stores a hash, then sends the raw invitation", async () => {
    const result = await provisionUsers(admin, [student], { bulk: true, classId: "class-a" });
    const [creation] = repo.createProfileWithCredential.mock.calls[0];
    const [, rawToken] = mail.sendActivationEmail.mock.calls[0];
    expect(creation).toMatchObject({ institutionId: "institution-a", classId: "class-a", invitation: { tokenHash: expect.stringMatching(/^[a-f0-9]{64}$/) } });
    expect(creation.invitation.tokenHash).not.toBe(rawToken);
    expect(result).toMatchObject({ created: 1, failed: 0, results: [{ status: "created", emailDelivery: "sent" }] });
    expect(JSON.stringify(result)).not.toContain(rawToken);
    expect(repo.createProfileWithCredential.mock.invocationCallOrder[0]).toBeLessThan(mail.sendActivationEmail.mock.invocationCallOrder[0]);
  });
  it("reports email delivery failure without reporting the committed account as failed", async () => {
    mail.sendActivationEmail.mockRejectedValue(new Error("synthetic delivery failure"));
    const result = await provisionUsers(admin, [student], { bulk: true, classId: "class-a" });
    expect(result).toMatchObject({ created: 1, failed: 0, results: [{ status: "created", emailDelivery: "failed" }] });
  });
});
