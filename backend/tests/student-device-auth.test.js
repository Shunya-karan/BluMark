import { describe, expect, it, vi } from "vitest";
import { verifyStudentDevice } from "../src/modules/auth/studentDevice.js";

const student = { id: "student-1", role: "STUDENT", institutionId: "institution-1" };
const identifier = "registered-installation";
const active = { id: "device-uuid", profileId: student.id, deviceIdentifier: identifier, status: "ACTIVE" };
const database = (devices) => ({ device: { findMany: vi.fn().mockResolvedValue(devices) } });

describe("student device authentication", () => {
  it("allows the active installation and scopes the lookup to its institution", async () => {
    const db = database([active]);
    await expect(verifyStudentDevice(student, identifier, db)).resolves.toBe(active.id);
    expect(db.device.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ institutionId: student.institutionId }),
    }));
  });

  it.each([
    [undefined, [active]],
    ["another-installation", [active]],
    [identifier, [{ ...active, status: "REVOKED" }]],
    [identifier, [{ ...active, profileId: "another-student" }]],
  ])("rejects missing, mismatched, revoked or differently owned installations", async (id, devices) => {
    await expect(verifyStudentDevice(student, id, database(devices))).rejects.toMatchObject({
      statusCode: 403,
      message: "This device is not registered for this user.",
    });
  });

  it("allows onboarding and pending registration without attendance approval", async () => {
    await expect(verifyStudentDevice(student, identifier, database([]))).resolves.toBeNull();
    await expect(verifyStudentDevice(student, identifier, database([{ ...active, status: "PENDING" }])))
      .resolves.toBeNull();
  });
});
