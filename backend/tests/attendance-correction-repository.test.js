import { expect, it, vi } from "vitest";

const db = vi.hoisted(() => {
  const findFirst = vi.fn();
  return { attendanceCorrectionRequest: { findFirst }, $transaction: vi.fn() };
});
vi.mock("../src/config/prisma.js", () => ({ default: db }));
const repo = await import("../src/modules/attendanceCorrections/correction.repository.js");

it("restricts lookup to the current tenant and original student or teacher", async () => {
  await repo.findRequest({ id: "student-a", institutionId: "tenant-a", role: "STUDENT" }, "request-b");
  expect(db.attendanceCorrectionRequest.findFirst).toHaveBeenLastCalledWith(expect.objectContaining({
    where: { institutionId: "tenant-a", studentId: "student-a", id: "request-b" },
  }));
  await repo.findRequest({ id: "teacher-b", institutionId: "tenant-b", role: "TEACHER" }, "request-a");
  expect(db.attendanceCorrectionRequest.findFirst).toHaveBeenLastCalledWith(expect.objectContaining({
    where: { institutionId: "tenant-b", session: { institutionId: "tenant-b", teacherId: "teacher-b" }, id: "request-a" },
  }));
});

it.each(["P2002", "P2034"])("reports duplicate or concurrent writes as conflicts (%s)", async (code) => {
  db.$transaction.mockRejectedValueOnce({ code });
  const work = vi.fn();
  await expect(repo.withCorrectionTransaction(work)).rejects.toMatchObject({ statusCode: 409 });
  expect(db.$transaction).toHaveBeenLastCalledWith(work, { isolationLevel: "Serializable" });
});
