import prisma from "../../config/prisma.js";
import AppError from "../../utils/AppError.js";

export const requestInclude = {
  session: { select: {
    id: true, startsAt: true, status: true,
    timetableSlot: { select: { attendanceKind: true } },
    teacher: { select: { fullName: true } },
    classSubject: { select: { subject: { select: { id: true, name: true, code: true } } } },
  } },
  student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } },
  reviewer: { select: { fullName: true } },
};

export function requestScope(user) {
  return { institutionId: user.institutionId, ...(user.role === "STUDENT"
    ? { studentId: user.id }
    : { session: { teacherId: user.id, institutionId: user.institutionId } }) };
}

export function findRequest(user, id, db = prisma) {
  return db.attendanceCorrectionRequest.findFirst({ where: { ...requestScope(user), id }, include: requestInclude });
}

export async function listRequests(user, query) {
  const scope = requestScope(user);
  const where = {
    ...scope,
    ...(query.status ? { status: query.status } : {}),
    createdAt: { gte: query.from, lte: query.to },
    session: {
      ...scope.session,
      ...(query.subjectId ? { classSubject: { subjectId: query.subjectId } } : {}),
    },
    ...(query.search ? { OR: [
      { session: { classSubject: { subject: { name: { contains: query.search, mode: "insensitive" } } } } },
      ...(user.role === "TEACHER" ? [{ student: { fullName: { contains: query.search, mode: "insensitive" } } }] : []),
    ] } : {}),
  };
  const [requests, total, counts] = await Promise.all([
    prisma.attendanceCorrectionRequest.findMany({ where, include: requestInclude,
      orderBy: [{ createdAt: "desc" }, { id: "desc" }], skip: (query.page - 1) * query.limit, take: query.limit }),
    prisma.attendanceCorrectionRequest.count({ where }),
    prisma.attendanceCorrectionRequest.groupBy({ by: ["status"], where: scope, _count: { _all: true } }),
  ]);
  return {
    requests: requests.map(publicRequest),
    pagination: { page: query.page, total, totalPages: Math.ceil(total / query.limit) },
    counts: Object.fromEntries(counts.map((item) => [item.status, item._count._all])),
  };
}

export function publicRequest(row) {
  const { institutionId, studentId, attendanceRecordId, originalRecordUpdatedAt, reviewedBy, ...visible } = row;
  return visible;
}

export function findPolicy(institutionId, db = prisma) {
  return db.institution.findUnique({ where: { id: institutionId }, select: {
    attendanceCorrectionDays: true, attendanceCorrectionAllowExpired: true,
  } });
}

export async function findEligibleSession(db, institutionId, studentId, sessionId) {
  const session = await db.attendanceSession.findFirst({
    where: { id: sessionId, institutionId },
    select: {
      id: true, teacherId: true, status: true, startsAt: true, endedAt: true, expiresAt: true, rosterCaptured: true,
      roster: { where: { studentId, institutionId }, select: { studentId: true } },
      classSubject: { select: { classId: true, subject: { select: { name: true } } } },
    },
  });
  if (!session) return null;
  if (session.rosterCaptured) return session.roster.length ? session : null;
  const enrollment = await db.enrollment.findFirst({
    where: { studentId, institutionId, classId: session.classSubject.classId, enrolledAt: { lte: session.startsAt }, isActive: true },
    select: { studentId: true },
  });
  return enrollment ? session : null;
}

export function readRecord(db, institutionId, studentId, sessionId) {
  return (db ?? prisma).attendanceRecord.findFirst({
    where: { institutionId, studentId, sessionId }, select: { id: true, status: true, updatedAt: true },
  });
}

export async function withCorrectionTransaction(work) {
  try {
    return await prisma.$transaction(work, { isolationLevel: "Serializable" });
  } catch (error) {
    if (error.code === "P2002" || error.code === "P2034") {
      throw new AppError("Attendance or a request changed. Refresh and try again.", 409);
    }
    throw error;
  }
}

export function existingRequests(user, sessionIds) {
  return prisma.attendanceCorrectionRequest.findMany({
    where: { institutionId: user.institutionId, studentId: user.id, sessionId: { in: sessionIds } },
    select: { id: true, sessionId: true, status: true },
  });
}
