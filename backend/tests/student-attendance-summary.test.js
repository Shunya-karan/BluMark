import { beforeEach, describe, expect, it, vi } from "vitest";

const repository = vi.hoisted(() => ({
  findStudentProfile: vi.fn(), findActiveEnrollments: vi.fn(),
  findSubjectForStudent: vi.fn(), findAttendancePolicy: vi.fn(), findSubjectTargets: vi.fn(),
  findEligibleSessions: vi.fn(), countEligibleSessions: vi.fn(),
  findTimetableSlots: vi.fn(), findNotifications: vi.fn(),
}));
vi.mock("../src/modules/students/student.repository.js", () => repository);
vi.mock("../src/utils/s3Storage.js", () => ({ getStudyMaterialSignedUrl: vi.fn() }));
const service = await import("../src/modules/students/student.service.js");
const student = { id: "student-a", institutionId: "institution-a" };

function session(status, index = 0) {
  return {
    id: `session-${index}`, startsAt: new Date("2026-12-07T08:00:00Z"),
    expiresAt: new Date("2026-12-07T09:00:00Z"),
    classSubject: { subject: { id: "math", name: "Math", code: "MATH" } },
    records: status ? [{ id: `record-${index}`, status }] : [],
  };
}

beforeEach(() => {
  vi.clearAllMocks();
  repository.findStudentProfile.mockImplementation(async (id) => ({ id, institution: {} }));
  repository.findActiveEnrollments.mockResolvedValue([
    { classId: "class-a", enrolledAt: new Date("2026-12-07T00:00:00Z") },
  ]);
  repository.findEligibleSessions.mockResolvedValue([]);
  repository.countEligibleSessions.mockResolvedValue(0);
  repository.findTimetableSlots.mockResolvedValue([]);
  repository.findNotifications.mockResolvedValue([]);
});

describe("student attendance identity and calculations", () => {
  it("returns zero for a newly enrolled student even when another student has attendance", async () => {
    repository.findEligibleSessions.mockImplementation(async ({ studentId, institutionId }) => {
      expect(institutionId).toBe(student.institutionId);
      return studentId === "student-a" ? [] : [session("PRESENT")];
    });
    expect((await service.getDashboard(student)).attendance).toEqual({
      totalSessions: 0, presentSessions: 0, absentSessions: 0, attendancePercentage: 0,
    });
    expect((await service.getAttendanceSummary(student)).attendancePercentage).toBe(0);
    expect((await service.getAttendanceSummary({ ...student, id: "student-b" })).attendancePercentage).toBe(100);
  });

  it.each([
    ["dashboard", () => service.getDashboard(student)],
    ["summary", () => service.getAttendanceSummary(student)],
    ["history", () => service.getAttendanceHistory(student, { page: 1, limit: 20 })],
    ["filtered history", () => service.getAttendanceHistory(student, { page: 1, limit: 20, status: "ABSENT" })],
    ["calendar", () => service.getAttendanceCalendar(student, { year: 2026, month: 12 })],
    ["subjects", () => service.getAttendanceSubjects(student)],
  ])("scopes %s to the authenticated student and institution", async (_name, run) => {
    await run();
    expect(repository.findEligibleSessions).toHaveBeenCalledWith(expect.objectContaining({
      studentId: student.id, institutionId: student.institutionId,
      classIds: ["class-a"], enrolledAfter: new Date("2026-12-07T00:00:00Z"),
    }));
    for (const [options] of repository.countEligibleSessions.mock.calls) {
      expect(options).toMatchObject({ studentId: student.id, institutionId: student.institutionId });
    }
  });

  it("counts present, late and excused; missing records count as absent", async () => {
    repository.findEligibleSessions.mockResolvedValue(
      ["PRESENT", "LATE", "EXCUSED", "ABSENT", null].map(session),
    );
    const summary = await service.getAttendanceSummary(student);
    expect(summary).toMatchObject({
      totalSessions: 5, presentSessions: 3, absentSessions: 2, attendancePercentage: 60,
    });
    expect(summary.subjects[0]).toMatchObject({
      totalSessions: 5, presentSessions: 3, absentSessions: 2,
      lateSessions: 1, excusedSessions: 1, attendancePercentage: 60,
    });
  });
});

describe("subject attendance insight detail", () => {
  it.each(["foreign-subject", "unassigned-subject"])("rejects %s before loading history", async (subjectId) => {
    repository.findSubjectForStudent.mockResolvedValueOnce(null);
    await expect(service.getAttendanceInsightDetail(student, subjectId, { page: 1 }))
      .rejects.toMatchObject({ statusCode: 404 });
    expect(repository.findSubjectForStudent).toHaveBeenCalledWith("institution-a", ["class-a"], subjectId);
    expect(repository.findEligibleSessions).not.toHaveBeenCalled();
  });

  it("computes subject override, monthly trends and history only for the requested kind", async () => {
    repository.findSubjectForStudent.mockResolvedValueOnce({ subject: { id: "math" } });
    repository.findAttendancePolicy.mockResolvedValueOnce({ attendanceTargetPercent: "80" });
    repository.findSubjectTargets.mockResolvedValueOnce([{ id: "math", attendanceTargetPercent: "85" }]);
    repository.findEligibleSessions.mockResolvedValueOnce([
      { ...session("LATE", 1), timetableSlot: { attendanceKind: "PRACTICAL" } },
      { ...session(null, 2), startsAt: new Date("2026-11-15T08:00Z"), timetableSlot: { attendanceKind: "PRACTICAL" } },
      { ...session("EXCUSED", 3), timetableSlot: { attendanceKind: "LECTURE" } },
    ]);
    const detail = await service.getAttendanceInsightDetail(student, "math", { page: 1, kind: "PRACTICAL" });
    expect(detail).toMatchObject({ targetPercent: 85, targetSource: "SUBJECT", totalSessions: 2, attendedSessions: 1, attendancePercentage: 50 });
    expect(detail.history.map(({ status }) => status)).toEqual(["LATE", "ABSENT"]);
    expect(detail.trend.map(({ month, percentage }) => [month, percentage])).toEqual([["2026-11", 0], ["2026-12", 100]]);
    expect(repository.findEligibleSessions).toHaveBeenCalledWith(expect.objectContaining({
      institutionId: "institution-a", studentId: "student-a", filters: { subjectId: "math" },
    }));
  });
});
