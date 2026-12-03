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
  ])("rejects missing, mismatched or revoked installations", async (id, devices) => {
    await expect(verifyStudentDevice(student, id, database(devices))).rejects.toMatchObject({
      statusCode: 403,
      message: "This device is not registered for this user.",
    });
  });

  it("distinguishes a phone registered to a different student", async () => {
    const otherDevice = { ...active, profileId: "another-student" };
    await expect(verifyStudentDevice(student, identifier, database([otherDevice])))
      .rejects.toMatchObject({
        message: "This device is already registered to another student.",
        details: { deviceSetup: "deviceOwnedByAnotherStudent" },
      });
  });

  it("allows a different student with a different unregistered device", async () => {
    const otherStudent = { ...student, id: "another-student" };
    const db = database([]);
    await expect(verifyStudentDevice(otherStudent, "another-installation", db)).resolves.toBeNull();
    expect(db.device.findMany.mock.calls[0][0].where.OR).toEqual([
      { profileId: otherStudent.id, status: { in: ["ACTIVE", "PENDING"] } },
      { deviceIdentifier: "another-installation" },
    ]);
  });

  it("distinguishes replacement from a pending registration on another phone", async () => {
    await expect(verifyStudentDevice(student, "new-installation", database([active])))
      .rejects.toMatchObject({ details: { deviceSetup: "replacement" } });
    await expect(verifyStudentDevice(student, "new-installation", database([{ ...active, status: "PENDING" }])))
      .rejects.toMatchObject({ details: { deviceSetup: "pendingElsewhere" } });
  });

  it("allows onboarding and pending registration without attendance approval", async () => {
    await expect(verifyStudentDevice(student, identifier, database([]))).resolves.toBeNull();
    await expect(verifyStudentDevice(student, identifier, database([{ ...active, status: "PENDING" }])))
      .resolves.toBeNull();
  });
});
