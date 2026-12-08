import { describe, expect, it, vi } from "vitest";

const prisma = vi.hoisted(() => ({
  notification: { updateMany: vi.fn(), findFirst: vi.fn() },
  enrollment: { findFirst: vi.fn() },
}));
vi.mock("../src/config/prisma.js", () => ({ default: prisma }));

const {
  findClassStudentById,
  markTeacherNotificationRead,
} = await import("../src/modules/teachers/teacher.repository.js");

describe("teacher tenant boundaries", () => {
  it("scopes class enrollment lookup to the signed-in institution and teacher", async () => {
    const foreignEnrollment = { institutionId: "institution-b", classId: "class-b", studentId: "student-b" };
    prisma.enrollment.findFirst.mockImplementation(async ({ where }) =>
      where.institutionId === foreignEnrollment.institutionId ? foreignEnrollment : null,
    );
    expect(await findClassStudentById("teacher-a", "institution-a", "class-b", "student-b")).toBeNull();
    expect(prisma.enrollment.findFirst.mock.lastCall[0].where).toMatchObject({
      institutionId: "institution-a",
      schoolClass: { subjects: { some: { teacherId: "teacher-a", institutionId: "institution-a" } } },
    });
  });

  it("cannot mark another institution's notification as read", async () => {
    const foreignNotification = { institutionId: "institution-b", recipientId: "teacher-b", id: "notification-b" };
    prisma.notification.updateMany.mockImplementation(async ({ where }) => ({
      count: Object.entries(foreignNotification).every(([key, value]) => where[key] === value) ? 1 : 0,
    }));
    expect(await markTeacherNotificationRead("institution-a", "teacher-a", "notification-b")).toEqual({ count: 0 });
    expect(prisma.notification.updateMany.mock.lastCall[0].where).toMatchObject({
      institutionId: "institution-a", recipientId: "teacher-a", id: "notification-b",
    });
  });
});
