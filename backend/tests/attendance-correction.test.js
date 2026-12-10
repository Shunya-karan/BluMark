import { beforeEach, describe, expect, it, vi } from "vitest";

const h = vi.hoisted(() => ({
  findRequest: vi.fn(), findEligibleSession: vi.fn(), findPolicy: vi.fn(), readRecord: vi.fn(),
  createAuditLog: vi.fn(), requestCreate: vi.fn(), requestUpdate: vi.fn(),
  markCreate: vi.fn(), markUpdate: vi.fn(), notify: vi.fn(),
}));
vi.mock("../src/modules/attendanceCorrections/correction.repository.js", () => ({
  ...h, requestInclude: {}, publicRequest: (request) => request, withCorrectionTransaction: (work) => work({
    attendanceCorrectionRequest: { create: h.requestCreate, updateMany: h.requestUpdate },
    attendanceRecord: { create: h.markCreate, updateMany: h.markUpdate },
    notification: { createMany: h.notify },
  }),
}));
vi.mock("../src/utils/auditLogger.js", () => ({ createAuditLog: h.createAuditLog }));
const service = await import("../src/modules/attendanceCorrections/correction.service.js");

const student = { id: "student-a", institutionId: "institution-a", role: "STUDENT" };
const teacher = { id: "teacher-a", institutionId: "institution-a", role: "TEACHER" };
const now = new Date();
const session = {
  id: "session-a", teacherId: teacher.id, status: "COMPLETED",
  startsAt: new Date(now - 7200000), endedAt: new Date(now - 3600000), expiresAt: new Date(now - 3600000),
  teacher: { fullName: "Teacher" }, classSubject: { subject: { name: "Mathematics" } },
};
const pending = {
  id: "request-a", institutionId: student.institutionId, studentId: student.id, sessionId: session.id,
  status: "PENDING", requestedStatus: "PRESENT", originalStatus: null, attendanceRecordId: null,
  originalRecordUpdatedAt: null, session,
};
const reason = "I attended the entire class.";
const approve = { decision: "APPROVED", reviewerRemarks: "Confirmed with the class register." };

beforeEach(() => {
  vi.resetAllMocks();
  h.findRequest.mockResolvedValue(pending);
  h.findEligibleSession.mockResolvedValue(session);
  h.findPolicy.mockResolvedValue(null);
  h.readRecord.mockResolvedValue(null);
  h.requestCreate.mockResolvedValue(pending);
  h.requestUpdate.mockResolvedValue({ count: 1 });
  h.markUpdate.mockResolvedValue({ count: 1 });
});

describe("attendance correction lifecycle", () => {
  it("uses the authenticated student and notifies both parties for a missing-record dispute", async () => {
    await service.submit(student, { sessionId: session.id, requestedStatus: "PRESENT", reason });
    expect(h.findEligibleSession).toHaveBeenCalledWith(expect.anything(), student.institutionId, student.id, session.id);
    expect(h.requestCreate).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({
      institutionId: student.institutionId, studentId: student.id, reason,
    }) }));
    expect(h.notify.mock.calls[0][0].data.map((item) => item.recipientId)).toEqual([student.id, teacher.id]);
    expect(h.markCreate).not.toHaveBeenCalled();
  });

  it("rejects missing eligibility, expired windows, and unchanged statuses", async () => {
    h.findEligibleSession.mockResolvedValueOnce(null);
    const input = { sessionId: session.id, requestedStatus: "PRESENT", reason };
    await expect(service.submit(student, input)).rejects.toMatchObject({ statusCode: 404 });
    h.findEligibleSession.mockResolvedValueOnce({ ...session, endedAt: new Date(now - 8 * 86400000) });
    await expect(service.submit(student, input)).rejects.toMatchObject({ statusCode: 422 });
    await expect(service.submit(student, { ...input, requestedStatus: "ABSENT" })).rejects.toMatchObject({ statusCode: 422 });
    expect(h.requestCreate).not.toHaveBeenCalled();
  });

  it("creates a missing record as manual and records the decision and notification", async () => {
    await expect(service.review(teacher, pending.id, approve)).resolves.toMatchObject({ status: "APPROVED" });
    expect(h.markCreate).toHaveBeenCalledWith({ data: expect.objectContaining({
      status: "PRESENT", method: "MANUAL", deviceId: null, rssi: null,
    }) });
    expect(h.requestUpdate).toHaveBeenCalledWith(expect.objectContaining({ where: { id: pending.id, institutionId: teacher.institutionId, status: "PENDING" } }));
    expect(h.createAuditLog).toHaveBeenCalledWith(expect.objectContaining({ actorId: teacher.id, action: "ATTENDANCE_CORRECTION_APPROVED" }));
    expect(h.notify.mock.calls[0][0].data[0]).toMatchObject({ recipientId: student.id, attendanceCorrectionRequestId: pending.id });
  });

  it("rejects a changed snapshot before touching the record or sending a notification", async () => {
    h.readRecord.mockResolvedValue({ id: "new-record", status: "LATE", updatedAt: now });
    await expect(service.review(teacher, pending.id, approve)).rejects.toMatchObject({ statusCode: 409 });
    expect(h.markCreate).not.toHaveBeenCalled();
    expect(h.markUpdate).not.toHaveBeenCalled();
    expect(h.notify).not.toHaveBeenCalled();
  });

  it("rejects unavailable or already-finalized requests before any write", async () => {
    h.findRequest.mockResolvedValueOnce(null);
    await expect(service.review(teacher, pending.id, approve)).rejects.toMatchObject({ statusCode: 404 });
    h.findRequest.mockResolvedValueOnce({ ...pending, status: "APPROVED" });
    await expect(service.review(teacher, pending.id, approve)).rejects.toMatchObject({ statusCode: 409 });
    expect(h.markCreate).not.toHaveBeenCalled();
  });

  it("does not emit alerts after a lost transition", async () => {
    h.requestUpdate.mockResolvedValue({ count: 0 });
    await expect(service.cancel(student, pending.id)).rejects.toMatchObject({ statusCode: 409 });
    expect(h.createAuditLog).not.toHaveBeenCalled();
    expect(h.notify).not.toHaveBeenCalled();
  });

  it("rejects or cancels without changing the attendance record", async () => {
    await expect(service.review(teacher, pending.id, { ...approve, decision: "REJECTED" })).resolves.toMatchObject({ status: "REJECTED" });
    await expect(service.cancel(student, pending.id)).resolves.toMatchObject({ status: "CANCELLED" });
    expect(h.markCreate).not.toHaveBeenCalled();
    expect(h.markUpdate).not.toHaveBeenCalled();
  });
});
