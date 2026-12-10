import { expect, it, vi } from "vitest";
import { dataset, summarizeRisk } from "../src/modules/teachers/teacher.risk.js";

const teacher = { institutionId: "tenant", id: "teacher" };
const assignment = { id: "a", classId: "c", subjectId: "s", schoolClass: { name: "Class" }, subject: { name: "Math", attendanceTargetPercent: 80 } };
const date = new Date("2026-01-01");
const enroll = studentId => ({ classId: "c", studentId, enrolledAt: date, student: { fullName: studentId } });

it("uses teacher and tenant scope, roster membership and a subject override", async () => {
  const db = {
    classSubject: { findMany: vi.fn().mockResolvedValue([assignment]) },
    institution: { findUnique: vi.fn().mockResolvedValue({ attendanceTargetPercent: 70 }) },
    enrollment: { findMany: vi.fn().mockResolvedValue([enroll("one"), enroll("two")]) },
    attendanceSession: { findMany: vi.fn().mockResolvedValue([
      { classSubjectId: "a", rosterCaptured: true, roster: [{ studentId: "one" }], records: [{ studentId: "one", status: "EXCUSED" }] },
      { classSubjectId: "a", rosterCaptured: true, roster: [{ studentId: "one" }], records: [] },
    ]) },
  };
  const { rows } = await dataset(teacher, {}, db);
  expect(db.classSubject.findMany).toHaveBeenCalledWith(expect.objectContaining({ where: { institutionId: "tenant", teacherId: "teacher" } }));
  expect(db.attendanceSession.findMany.mock.calls[0][0].where).toMatchObject({
    teacherId: "teacher", institutionId: "tenant", OR: [{ status: { in: ["COMPLETED", "EXPIRED"] } }, { status: "ACTIVE" }],
  });
  expect(rows[0]).toMatchObject({ attended: 1, missed: 1, targetPercent: 80, risk: "CRITICAL" });
  expect(rows[1]).toMatchObject({ total: 0, attendancePercentage: null, risk: "INSUFFICIENT_DATA" });
  db.attendanceSession.findMany.mockResolvedValueOnce([
    { classSubjectId: "a", rosterCaptured: true, roster: [{ studentId: "one" }],
      records: [{ studentId: "one", status: "PRESENT" }] },
  ]);
  expect((await dataset(teacher, {}, db)).rows[0]).toMatchObject({ attendancePercentage: 100, risk: "WARNING" });
  await expect(dataset(teacher, { classId: "outside" }, db)).rejects.toMatchObject({ statusCode: 404 });
});
it("counts a student once across assignments using their highest risk", () => {
  const rows = [{ studentId: "one", assignmentId: "a", risk: "WARNING" },
    { studentId: "one", assignmentId: "b", risk: "CRITICAL" },
    { studentId: "two", assignmentId: "a", risk: "INSUFFICIENT_DATA" }];
  expect(summarizeRisk(rows)).toMatchObject({ students: 2, critical: 1, defaulters: 1, attention: 1 });
});
