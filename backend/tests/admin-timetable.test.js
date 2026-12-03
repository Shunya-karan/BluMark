import { describe, expect, it, vi } from "vitest";
import express from "express";
import request from "supertest";

const db = vi.hoisted(() => ({
  timetableSlot: { findMany: vi.fn(), findFirst: vi.fn(), create: vi.fn(), createMany: vi.fn() },
  classSubject: { findFirst: vi.fn(), findMany: vi.fn() },
  auditLog: { create: vi.fn(), createMany: vi.fn() },
  $queryRaw: vi.fn(),
  $transaction: vi.fn(),
}));
vi.mock("../src/config/prisma.js", () => ({ default: db }));
vi.mock("../src/middleware/authenticate.js", () => ({
  default: (req, _res, next) => { req.user = { id: "admin", role: "INSTITUTION_ADMIN", institutionId: "institution" }; next(); },
}));
const router = (await import("../src/modules/admin/timetable/timetable.routes.js")).default;
const app = express();
app.use(express.json(), router);
app.use((error, _req, res, _next) => res.status(error.statusCode || 500).json({ message: error.message }));
const assignment = "b20fccea-6fd9-46b4-8bd2-7a86a2f45cd1";
const body = { classSubjectId: assignment, weekday: 1, startTime: "09:00", endTime: "10:00", room: "A" };
describe("admin timetable", () => {
  it("rejects invalid time ranges", async () => {
    const response = await request(app).post("/timetable").send({ ...body, endTime: "08:00" });
    expect(response.status).toBe(400);
  });
  it("rejects overlapping class or teacher slots", async () => {
    db.$transaction.mockImplementation((callback) => callback(db));
    db.classSubject.findFirst.mockResolvedValue({ classId: "class", teacherId: "teacher" });
    db.timetableSlot.findFirst.mockResolvedValue({ id: "overlap" });
    const response = await request(app).post("/timetable").send(body);
    expect(response.status).toBe(409);
    expect(db.timetableSlot.create).not.toHaveBeenCalled();
  });
  it("rejects assignments belonging to another class", async () => {
    db.$transaction.mockImplementation((callback) => callback(db));
    db.classSubject.findMany.mockResolvedValue([]);
    db.timetableSlot.findMany.mockResolvedValue([]);
    const response = await request(app).post("/timetable/bulk").send({
      classId: "c1812b09-f283-4dc7-a802-90928fed6e48",
      slots: [body, { ...body, weekday: 2 }],
    });
    expect(response.status).toBe(404);
  });

  it("rejects a later conflicting slot within the transaction", async () => {
    db.$transaction.mockImplementation((callback) => callback(db));
    db.classSubject.findMany.mockResolvedValue([{ id: assignment, teacherId: "teacher" }]);
    db.timetableSlot.findMany.mockResolvedValue([]);
    const response = await request(app).post("/timetable/bulk").send({
      classId: "c1812b09-f283-4dc7-a802-90928fed6e48", slots: [body, body],
    });
    expect(response.status).toBe(409);
    expect(response.body.message).toContain("Slot 2");
  });

  it("inserts a valid batch using bulk writes", async () => {
    db.$transaction.mockImplementation((callback) => callback(db));
    db.classSubject.findMany.mockResolvedValue([{ id: assignment, teacherId: "teacher" }]);
    db.timetableSlot.findMany.mockResolvedValue([]);
    const response = await request(app).post("/timetable/bulk").send({
      classId: "c1812b09-f283-4dc7-a802-90928fed6e48",
      slots: [body, { ...body, weekday: 2 }],
    });
    expect(response.status).toBe(201);
    expect(db.timetableSlot.createMany.mock.calls.at(-1)[0].data).toHaveLength(2);
    expect(db.auditLog.createMany.mock.calls.at(-1)[0].data).toHaveLength(2);
  });

  it("creates a slot for a verified assignment", async () => {
    db.$transaction.mockImplementation((callback) => callback(db));
    db.classSubject.findFirst.mockResolvedValue({ classId: "class", teacherId: "teacher" });
    db.timetableSlot.findFirst.mockResolvedValue(null);
    db.timetableSlot.create.mockResolvedValue({ id: "slot" });
    const response = await request(app).post("/timetable").send(body);
    expect(response.status).toBe(201);
    expect(db.timetableSlot.create.mock.calls.at(-1)[0].data.institutionId).toBe("institution");
  });
});
