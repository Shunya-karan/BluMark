import { beforeEach, expect, it, vi } from "vitest";
import request from "supertest";

const mocks = vi.hoisted(() => ({
  findMany: vi.fn(), count: vi.fn(), resolveAuthenticatedContext: vi.fn(),
}));
vi.mock("../src/config/prisma.js", () => ({
  default: { notification: { findMany: mocks.findMany, count: mocks.count } },
}));
vi.mock("../src/modules/auth/auth.service.js", async (original) => ({
  ...(await original()), resolveAuthenticatedContext: mocks.resolveAuthenticatedContext,
}));

const { default: app } = await import("../src/app.js");
const teacher = { id: "teacher-1", institutionId: "institution-1", role: "TEACHER" };
const path = "/api/v1/teacher/notifications";

beforeEach(() => {
  vi.clearAllMocks();
  mocks.resolveAuthenticatedContext.mockResolvedValue({
    user: teacher, institutionId: teacher.institutionId,
  });
  mocks.findMany.mockResolvedValue([{ id: "notification-1", title: "Reminder", body: "Meeting at 10" }]);
  mocks.count.mockResolvedValue(21);
});

it("returns the teacher's inbox with message bodies and scoped pagination", async () => {
  const res = await request(app).get(path + "?page=2").set("Authorization", "Bearer token");
  expect(res.status).toBe(200);
  expect(res.body.data.notifications[0].body).toBe("Meeting at 10");
  expect(res.body.data.pagination).toEqual({ page: 2, limit: 20, total: 21, totalPages: 2 });
  const where = { institutionId: teacher.institutionId, recipientId: teacher.id };
  expect(mocks.findMany).toHaveBeenCalledWith(expect.objectContaining({ where, skip: 20, take: 20 }));
  expect(mocks.count).toHaveBeenCalledWith({ where });
});

it("rejects unauthenticated, non-teacher and client-supplied recipient requests", async () => {
  expect((await request(app).get(path)).status).toBe(401);
  mocks.resolveAuthenticatedContext.mockResolvedValueOnce({ user: { ...teacher, role: "STUDENT" } });
  expect((await request(app).get(path).set("Authorization", "Bearer token")).status).toBe(403);
  expect((await request(app).get(path + "?recipientId=another-teacher")
    .set("Authorization", "Bearer token")).status).toBe(400);
  expect(mocks.findMany).not.toHaveBeenCalled();
});
