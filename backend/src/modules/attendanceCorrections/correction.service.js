import AppError from "../../utils/AppError.js";
import { createAuditLog } from "../../utils/auditLogger.js";
import * as repo from "./correction.repository.js";

export const requestedStatuses = ["PRESENT", "LATE", "EXCUSED", "ABSENT"];
const day = 86_400_000;

export function allowedStatuses(original) {
  return requestedStatuses.filter((status) => status !== (original ?? "ABSENT"));
}

export function sessionIsEligible(session, policy, now = new Date(), enforceDeadline = true) {
  if (!session || session.startsAt > now) return false;
  if (session.status !== "COMPLETED" && !(session.status === "EXPIRED" && (policy?.attendanceCorrectionAllowExpired ?? false))) return false;
  const endedAt = session.status === "EXPIRED" ? session.expiresAt : (session.endedAt ?? session.expiresAt);
  return endedAt <= now && (!enforceDeadline || now - endedAt <= (policy?.attendanceCorrectionDays ?? 7) * day);
}

export function matchesSnapshot(request, record) {
  return (record?.id ?? null) === request.attendanceRecordId &&
    (record?.status ?? null) === request.originalStatus &&
    (record?.updatedAt?.getTime() ?? null) === (request.originalRecordUpdatedAt?.getTime() ?? null);
}

function ensurePending(request) {
  if (!request) throw new AppError("Attendance request not found.", 404);
  if (request.status !== "PENDING") throw new AppError("This request has already been finalized.", 409);
}

async function writeEvents(tx, user, request, action, recipientIds, title) {
  await createAuditLog({ tx, institutionId: user.institutionId, actorId: user.id,
    action, entityType: "AttendanceCorrectionRequest", entityId: request.id,
    details: { sessionId: request.sessionId, originalStatus: request.originalStatus, requestedStatus: request.requestedStatus },
  });
  await tx.notification.createMany({ data: [...new Set(recipientIds)].map((recipientId) => ({
    institutionId: user.institutionId, recipientId, type: "ATTENDANCE_CORRECTION",
    title, body: request.session.classSubject.subject.name,
    attendanceCorrectionRequestId: request.id,
  })) });
}

export async function getRequest(user, id) {
  const request = await repo.findRequest(user, id);
  if (!request) throw new AppError("Attendance request not found.", 404);
  const visible = repo.publicRequest(request);
  if (user.role !== "TEACHER" || request.status !== "PENDING") return visible;
  const record = await repo.readRecord(undefined, request.institutionId, request.studentId, request.sessionId);
  return { ...visible, currentStatus: record?.status ?? null, originalChanged: !matchesSnapshot(request, record) };
}

export async function submit(user, input) {
  return repo.withCorrectionTransaction(async (tx) => {
    const { institutionId, id: studentId } = user;
    const [session, policy] = await Promise.all([
      repo.findEligibleSession(tx, institutionId, studentId, input.sessionId),
      repo.findPolicy(institutionId, tx),
    ]);
    if (!session) throw new AppError("Attendance session not found.", 404);
    if (!sessionIsEligible(session, policy)) throw new AppError("This session is outside the correction policy or submission window.", 422);
    const record = await repo.readRecord(tx, institutionId, studentId, session.id);
    if (!allowedStatuses(record?.status).includes(input.requestedStatus)) throw new AppError("Choose a different attendance status.", 422);
    const request = await tx.attendanceCorrectionRequest.create({ data: {
      institutionId, studentId, sessionId: session.id, attendanceRecordId: record?.id,
      originalStatus: record?.status, originalRecordUpdatedAt: record?.updatedAt,
      requestedStatus: input.requestedStatus, reason: input.reason,
    }, include: repo.requestInclude });
    await writeEvents(tx, user, request, "ATTENDANCE_CORRECTION_SUBMITTED", [studentId, session.teacherId], "Attendance correction requested");
    return repo.publicRequest(request);
  });
}

export async function cancel(user, id) {
  return repo.withCorrectionTransaction(async (tx) => {
    const request = await repo.findRequest(user, id, tx);
    ensurePending(request);
    const updated = await transition(tx, request, { status: "CANCELLED", cancelledAt: new Date() });
    await writeEvents(tx, user, request, "ATTENDANCE_CORRECTION_CANCELLED", [user.id], "Attendance request cancelled");
    return repo.publicRequest({ ...request, ...updated });
  });
}

async function transition(tx, request, data) {
  const result = await tx.attendanceCorrectionRequest.updateMany({
    where: { id: request.id, institutionId: request.institutionId, status: "PENDING" }, data,
  });
  if (result.count !== 1) throw new AppError("This request has already been finalized.", 409);
  return data;
}

export async function review(user, id, { decision, reviewerRemarks }) {
  return repo.withCorrectionTransaction(async (tx) => {
    const request = await repo.findRequest(user, id, tx);
    ensurePending(request);
    if (decision === "APPROVED") {
      const { institutionId, studentId, sessionId } = request;
      const [session, policy, record] = await Promise.all([
        repo.findEligibleSession(tx, institutionId, studentId, sessionId),
        repo.findPolicy(institutionId, tx),
        repo.readRecord(tx, institutionId, studentId, sessionId),
      ]);
      if (!sessionIsEligible(session, policy, new Date(), false)) throw new AppError("This session is no longer eligible.", 409);
      if (!matchesSnapshot(request, record)) throw new AppError("Attendance changed after submission. Review the current record before deciding. Approval of the original request is blocked.", 409);
      if (!allowedStatuses(record?.status).includes(request.requestedStatus)) throw new AppError("The requested status is no longer applicable.", 409);
      const data = { status: request.requestedStatus, method: "MANUAL", deviceId: null, rssi: null };
      if (record) {
        const changed = await tx.attendanceRecord.updateMany({
          where: { id: record.id, institutionId, studentId, sessionId, updatedAt: record.updatedAt, status: record.status },
          data,
        });
        if (changed.count !== 1) throw new AppError("Attendance changed after submission.", 409);
      } else {
        await tx.attendanceRecord.create({ data: { institutionId, studentId, sessionId, ...data } });
      }
    }
    const updated = await transition(tx, request, { status: decision, reviewedBy: user.id, reviewerRemarks, reviewedAt: new Date() });
    await writeEvents(tx, user, request, "ATTENDANCE_CORRECTION_" + decision, [request.studentId],
      decision === "APPROVED" ? "Attendance correction approved" : "Attendance correction rejected");
    return repo.publicRequest({ ...request, ...updated, reviewer: { fullName: request.session.teacher.fullName } });
  });
}

export async function annotateHistory(user, records, sessions, enrollments) {
  if (!records.length) return records;
  const [policy, requests] = await Promise.all([
    repo.findPolicy(user.institutionId),
    repo.existingRequests(user, records.map((record) => record.sessionId)),
  ]);
  const bySession = new Map(requests.map((request) => [request.sessionId, request]));
  const sessionMap = new Map(sessions.map((session) => [session.id, session]));
  return records.map((record) => {
    const previous = bySession.get(record.sessionId);
    const session = sessionMap.get(record.sessionId);
    const rosterEligible = session?.rosterCaptured || enrollments.some((enrollment) =>
      enrollment.classId === session?.classSubject.classId && enrollment.enrolledAt <= session.startsAt);
    return { ...record, correction: previous ?? null, sessionKind: session?.timetableSlot?.attendanceKind ?? null,
      correctionOptions: !previous && rosterEligible && sessionIsEligible(session, policy) ? allowedStatuses(record.id == null ? null : record.status) : [] };
  });
}
