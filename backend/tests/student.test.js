import { beforeEach, describe, expect, it, vi } from "vitest";
import request from "supertest";

const m = vi.hoisted(() => ({
  resolveAuthenticatedContext: vi.fn(),
  getDashboard: vi.fn(), getProfile: vi.fn(), editProfile: vi.fn(),
  getAttendanceInsights: vi.fn(), getAttendanceInsightDetail: vi.fn(),
  getAttendanceSummary: vi.fn(), getAttendanceHistory: vi.fn(), getAttendanceCalendar: vi.fn(), getAttendanceSubjects: vi.fn(),
  getTimetable: vi.fn(), getTodayTimetable: vi.fn(), getUpcomingTimetable: vi.fn(),
  getSubjects: vi.fn(), getSubject: vi.fn(), getStudyMaterials: vi.fn(), getStudyMaterial: vi.fn(),
  getNotifications: vi.fn(), getNotification: vi.fn(), readNotification: vi.fn(), readAllNotifications: vi.fn(),
  getDevice: vi.fn(), registerDevice: vi.fn(), requestDeviceReplacement: vi.fn(),
}));

vi.mock("../src/modules/auth/auth.service.js", async (importOriginal) => ({
  ...(await importOriginal()),
  resolveAuthenticatedContext: m.resolveAuthenticatedContext,
}));
vi.mock("../src/modules/students/student.service.js", () => ({ ...m }));
vi.mock("../src/repositories/database.repository.js", () => ({
  checkDatabaseConnection: vi.fn(), disconnectDatabase: vi.fn(),
}));

const { default: app } = await import("../src/app.js");
const student = { id: "10000000-0000-4000-8000-000000000001", institutionId: "20000000-0000-4000-8000-000000000001", role: "STUDENT" };

beforeEach(() => {
  vi.clearAllMocks();
  m.resolveAuthenticatedContext.mockResolvedValue({ user: student, institutionId: student.institutionId, sessionId: "family", authUser: { id: student.id } });
  m.getDashboard.mockResolvedValue({ profile: student });
  m.getProfile.mockResolvedValue(student);
  m.getAttendanceSummary.mockResolvedValue({ totalSessions: 0 });
  m.getTimetable.mockResolvedValue({ slots: [] });
  m.getSubjects.mockResolvedValue({ subjects: [] });
  m.getNotifications.mockResolvedValue({ notifications: [], pagination: {} });
  m.getDevice.mockResolvedValue({ activeDevice: null, pendingDevice: null });
});

describe("student API access boundary", () => {
  it("requires a JWT", async () => {
    expect((await request(app).get("/api/v1/student/dashboard")).status).toBe(401);
  });

  it("rejects non-student roles before reaching a student service", async () => {
    m.resolveAuthenticatedContext.mockResolvedValueOnce({
      user: { ...student, role: "TEACHER" }, institutionId: student.institutionId, sessionId: "family", authUser: { id: student.id },
    });
    const response = await request(app).get("/api/v1/student/dashboard").set("Authorization", "Bearer token");
    expect(response.status).toBe(403);
    expect(m.getDashboard).not.toHaveBeenCalled();
  });

  it("uses only the JWT-derived student identity for dashboard access", async () => {
    const response = await request(app).get("/api/v1/student/dashboard").set("Authorization", "Bearer token");
    expect(response.status).toBe(200);
    expect(m.getDashboard).toHaveBeenCalledWith(student);
  });

  it("allows only editable profile fields", async () => {
    const bad = await request(app).patch("/api/v1/student/profile").set("Authorization", "Bearer token")
      .send({ role: "INSTITUTION_ADMIN" });
    expect(bad.status).toBe(400);
    const good = await request(app).patch("/api/v1/student/profile").set("Authorization", "Bearer token")
      .send({ fullName: "Updated Student", phone: "9999999999" });
    expect(good.status).toBe(200);
    expect(m.editProfile).toHaveBeenCalledWith(student, { fullName: "Updated Student", phone: "9999999999" });
  });

  it("validates private resource IDs and does not accept a student ID in routes", async () => {
    const invalid = await request(app).get("/api/v1/student/subjects/not-a-uuid").set("Authorization", "Bearer token");
    expect(invalid.status).toBe(400);
    expect(m.getSubject).not.toHaveBeenCalled();
  });

  it("validates insight filters and resolves subject detail with the authenticated student", async () => {
    const subjectId = "30000000-0000-4000-8000-000000000001";
    const path = "/api/v1/student/attendance/insights/" + subjectId;
    m.getAttendanceInsightDetail.mockResolvedValue({ history: [] });
    const bad = await request(app).get(path + "?institutionId=other").set("Authorization", "Bearer token");
    expect(bad.status).toBe(400);
    expect(m.getAttendanceInsightDetail).not.toHaveBeenCalled();
    const good = await request(app).get(path + "?kind=PRACTICAL&page=2").set("Authorization", "Bearer token");
    expect(good.status).toBe(200);
    expect(m.getAttendanceInsightDetail).toHaveBeenCalledWith(student, subjectId, { kind: "PRACTICAL", page: 2 });
  });

  it("synchronizes alerts only for the authenticated student", async () => {
    m.getAttendanceInsights.mockResolvedValue({ alertsCreated: 1 });
    const response = await request(app).post("/api/v1/student/attendance/insights/alerts")
      .set("Authorization", "Bearer token").send({ studentId: "other-student" });
    expect(response.status).toBe(200);
    expect(m.getAttendanceInsights).toHaveBeenCalledWith(student, { syncAlerts: true });
  });

  it("rejects correction mass assignment and disallows student review through the teacher API", async () => {
    const id = "30000000-0000-4000-8000-000000000001";
    const bad = await request(app).post("/api/v1/student/attendance/correction-requests")
      .set("Authorization", "Bearer token")
      .send({ sessionId: id, studentId: id, requestedStatus: "PRESENT", reason: "I attended the full class." });
    expect(bad.status).toBe(400);
    const review = await request(app).patch("/api/v1/teacher/attendance/correction-requests/" + id + "/review")
      .set("Authorization", "Bearer token")
      .send({ decision: "APPROVED", reviewerRemarks: "Verified." });
    expect(review.status).toBe(403);
  });

  it("publishes student routes in the existing Swagger document", async () => {
    const response = await request(app).get("/api/docs.json");
    expect(response.status).toBe(200);
    expect(response.body.paths["/api/v1/student/dashboard"]).toBeDefined();
    expect(response.body.paths["/api/v1/student/study-materials"]).toBeDefined();
    expect(response.body.paths["/api/v1/student/notifications/{notificationId}/read"]).toBeDefined();
  });
});
