import { describe, expect, it, vi } from "vitest";
import express from "express";
import request from "supertest";

const db = vi.hoisted(() => ({
  timetableSlot: { findMany: vi.fn(), findFirst: vi.fn(), create: vi.fn() },
  classSubject: { findFirst: vi.fn() },
  auditLog: { create: vi.fn() },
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
