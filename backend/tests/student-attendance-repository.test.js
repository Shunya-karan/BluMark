import { beforeEach, describe, expect, it, vi } from "vitest";

const prisma = vi.hoisted(() => ({ attendanceSession: {
  updateMany: vi.fn(), findMany: vi.fn(), count: vi.fn(),
} }));
vi.mock("../src/config/prisma.js", () => ({ default: prisma }));
const repository = await import("../src/modules/students/student.repository.js");
const context = {
  institutionId: "institution-a", studentId: "student-a", classIds: ["class-a"],
  enrolledAfter: new Date("2026-12-07T00:00:00Z"),
};

beforeEach(() => vi.clearAllMocks());

describe("student attendance query boundaries", () => {
  it.each(["findEligibleSessions", "countEligibleSessions"])("%s rejects missing identity before any database access", async (method) => {
    for (const field of ["studentId", "institutionId"]) {
      await expect(repository[method]({ ...context, [field]: undefined })).rejects.toMatchObject({ statusCode: 403 });
    }
    expect(prisma.attendanceSession.updateMany).not.toHaveBeenCalled();
    expect(prisma.attendanceSession.findMany).not.toHaveBeenCalled();
    expect(prisma.attendanceSession.count).not.toHaveBeenCalled();
  });

  it("restricts roster membership, records and legacy sessions to this student", async () => {
    await repository.findEligibleSessions(context);
    const query = prisma.attendanceSession.findMany.mock.calls[0][0];
    expect(query.where).toMatchObject({
      institutionId: context.institutionId, status: { in: ["COMPLETED", "EXPIRED"] },
      OR: [
        { rosterCaptured: true, roster: { some: { institutionId: context.institutionId, studentId: context.studentId } } },
        { rosterCaptured: false, classSubject: { classId: { in: context.classIds } }, startsAt: { gte: context.enrolledAfter } },
      ],
    });
    expect(query.include.records.where).toEqual({ institutionId: context.institutionId, studentId: context.studentId });
    await repository.countEligibleSessions(context);
    const countWhere = prisma.attendanceSession.count.mock.calls[0][0].where;
    expect(countWhere.startsAt.lte.getTime()).toBeLessThanOrEqual(Date.now());
    expect(query.where.startsAt.lte.getTime()).toBeLessThanOrEqual(Date.now());
    expect({ ...countWhere, startsAt: undefined }).toEqual({ ...query.where, startsAt: undefined });
  });
});
