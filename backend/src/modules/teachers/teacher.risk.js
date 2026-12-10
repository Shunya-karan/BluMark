import { Router } from "express";
import { z } from "zod";
import prisma from "../../config/prisma.js";
import validate from "../../middleware/validate.js";
import catchAsync from "../../utils/catchAsync.js";
import sendResponse from "../../utils/apiResponse.js";
import AppError from "../../utils/AppError.js";
import { attendanceInsight, insightPolicy, resolveInsightPolicy } from "../students/attendanceInsights.js";

const query = z.object({
  classId: z.uuid().optional(), subjectId: z.uuid().optional(), studentId: z.uuid().optional(),
  period: z.string().max(50).optional(), search: z.string().trim().max(80).optional(),
  from: z.iso.date().optional(), to: z.iso.date().optional(),
  kind: z.enum(["LECTURE", "PRACTICAL", "UNCLASSIFIED"]).optional(),
  risk: z.enum(["CRITICAL", "AT_RISK", "WARNING", "ON_TRACK", "INSUFFICIENT_DATA"]).optional(),
  sort: z.enum(["lowest", "highest"]).default("lowest"),
  page: z.coerce.number().int().min(1).max(10000).default(1),
}).strict().refine(q => !q.from || !q.to || q.from <= q.to);
const warning = z.object({ targets: z.array(z.object({ assignmentId: z.uuid(), studentId: z.uuid() }).strict()).min(1).max(20) }).strict();

const attended = new Set(["PRESENT", "LATE", "EXCUSED"]);
const priority = ["CRITICAL", "AT_RISK", "WARNING", "ON_TRACK", "INSUFFICIENT_DATA"];
export function summarizeRisk(rows) {
  const worst = new Map();
  const groups = new Map();
  for (const row of rows) {
    const rank = priority.indexOf(row.risk);
    worst.set(row.studentId, Math.min(worst.get(row.studentId) ?? priority.length, rank));
    if (rank < 3) {
      const group = groups.get(row.assignmentId) ?? { label: row.className + " · " + row.subjectName, count: 0 };
      group.count++;
      groups.set(row.assignmentId, group);
    }
  }
  const ranks = [...worst.values()];
  return { students: ranks.length, defaulters: ranks.filter(rank => rank < 2).length,
    critical: ranks.filter(rank => rank === 0).length, attention: ranks.filter(rank => rank < 3).length,
    mostAffected: [...groups.values()].sort((a,b) => b.count - a.count)[0] ?? null };
}

export async function dataset(user, q, db = prisma) {
  const { institutionId, id: teacherId } = user;
  const scope = { institutionId, teacherId };
  const assignments = await db.classSubject.findMany({ where: scope, select: {
    id: true, classId: true, subjectId: true,
    schoolClass: { select: { name: true, division: true, academicYear: true } },
    subject: { select: { name: true, attendanceTargetPercent: true } },
  } });
  if ((q.classId || q.subjectId) && !assignments.some(a => (!q.classId || a.classId === q.classId) && (!q.subjectId || a.subjectId === q.subjectId))) {
    throw new AppError("Assigned class or subject not found.", 404);
  }
  const selected = assignments.filter(a => (!q.classId || a.classId === q.classId) &&
    (!q.subjectId || a.subjectId === q.subjectId) && (!q.period || a.schoolClass.academicYear === q.period)
    && (!q.assignmentIds || q.assignmentIds.includes(a.id)));
  const now = new Date();
  const from = q.from ? new Date(q.from) : undefined;
  const until = q.to ? new Date(Date.parse(q.to) + 86400000) : undefined;
  const [institution, enrollments, sessions, pending] = await Promise.all([
    db.institution.findUnique({ where: { id: institutionId }, select: { attendanceTargetPercent: true, attendanceCriticalGap: true, attendanceWarningMisses: true } }),
    db.enrollment.findMany({ where: { institutionId, isActive: true, classId: { in: selected.map(a => a.classId) }, ...(q.studentId && { studentId: q.studentId }), ...(q.studentIds && { studentId: { in: q.studentIds } }) },
      ...(q.report && { take: 1001 }),
      select: { classId: true, studentId: true, enrolledAt: true, student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } } } }),
    db.attendanceSession.findMany({ where: { ...scope, classSubjectId: { in: selected.map(a => a.id) },
      startsAt: { gte: from, lt: until, lte: now },
      ...(q.sessionId && { id: q.sessionId }),
      OR: [{ status: { in: ["COMPLETED", "EXPIRED"] } }, { status: "ACTIVE", expiresAt: { lte: now } }] },
      orderBy: [{ startsAt: "desc" }, { id: "desc" }],
      ...(q.report && { take: 501 }),
      select: { id: true, classSubjectId: true, startsAt: true, rosterCaptured: true,
        timetableSlot: { select: { attendanceKind: true } },
        roster: { where: { institutionId, ...(q.studentId && { studentId: q.studentId }) }, select: { studentId: true } },
        records: { where: { institutionId, ...(q.studentId && { studentId: q.studentId }) }, select: { studentId: true, status: true } } } }),
    q.studentId && !q.report ? db.attendanceCorrectionRequest.findMany({ where: { institutionId, studentId: q.studentId, status: "PENDING",
      session: { ...scope, classSubjectId: { in: selected.map(a => a.id) } } },
      select: { id: true, sessionId: true, session: { select: { classSubjectId: true } } } }) : [],
  ]);
  if (q.report && (enrollments.length > 1000 || sessions.length > 500 || enrollments.length * sessions.length > 20000)) {
    throw new AppError("Report is too large. Choose a shorter date range.", 422);
  }
  const policy = resolveInsightPolicy(insightPolicy(), institution);
  const groups = new Map();
  const byClass = new Map();
  for (const enrollment of enrollments) {
    const members = byClass.get(enrollment.classId) ?? [];
    members.push(enrollment);
    byClass.set(enrollment.classId, members);
  }
  for (const a of selected) {
    const members = new Map();
    groups.set(a.id, members);
    for (const e of byClass.get(a.classId) ?? []) members.set(e.studentId, {
      studentId: e.studentId, name: e.student.fullName, rollNumber: e.student.studentDetails?.studentNumber,
      className: [a.schoolClass.name, a.schoolClass.division].filter(Boolean).join(" "), subjectName: a.subject.name,
      assignmentId: a.id, classId: a.classId, subjectId: a.subjectId, enrolledAt: e.enrolledAt,
      targetPercent: Number(a.subject.attendanceTargetPercent ?? policy.targetPercent), total: 0, attended: 0, present: 0, history: [],
    });
  }
  for (const session of sessions) {
    const kind = session.timetableSlot?.attendanceKind ?? "UNCLASSIFIED";
    if (q.kind && q.kind !== kind) continue;
    const members = groups.get(session.classSubjectId);
    const marks = new Map(session.records.map(r => [r.studentId, r.status]));
    const ids = session.rosterCaptured ? session.roster.map(r => r.studentId) : members.keys();
    for (const id of ids) {
      const row = members.get(id);
      if (!row || (!session.rosterCaptured && row.enrolledAt > session.startsAt)) continue;
      const status = marks.get(id) ?? "ABSENT";
      row.total++;
      if (attended.has(status)) row.attended++;
      if (status === "PRESENT") row.present++;
      if (q.studentId || q.report) row.history.push({
        sessionId: session.id, startsAt: session.startsAt, kind, status,
        ...(q.report && { recordedStatus: marks.get(id) ?? "UNMARKED" }),
      });
    }
  }
  const rows = [...groups.values()].flatMap(members => [...members.values()]).map(({ enrolledAt, history, present, ...row }) => {
    const monthly = new Map();
    for (const record of history) {
      const month = record.startsAt.toISOString().slice(0, 7);
      const bucket = monthly.get(month) ?? { month, attended: 0, total: 0 };
      bucket.total++;
      if (attended.has(record.status)) bucket.attended++;
      monthly.set(month, bucket);
    }
    const risk = attendanceInsight(row.attended, row.total, row.targetPercent, policy.criticalGap, policy.warningMisses);
    return { ...row, ...(q.report && { history, present }), missed: row.total - row.attended, ...risk,
      ...(q.studentId && !q.report ? { history: history.slice(0, 100), recentMissed: history.filter(r => r.status === "ABSENT").slice(0, 5),
        trend: [...monthly.values()].slice(0, 12).reverse().map(m => ({ ...m, percentage: 100 * m.attended / m.total })),
        pendingCorrections: pending.filter(p => p.session.classSubjectId === row.assignmentId).map(({id, sessionId}) => ({id, sessionId})) } : {}),
    };
  });
  if (q.studentId && !rows.length) throw new AppError("Assigned student not found.", 404);
  return { rows, assignments, policy, sessions };
}

export const teacherRiskRoutes = Router();
teacherRiskRoutes.get("/", validate(query, "query"), catchAsync(async (req, res) => {
  const q = req.query;
  const { rows, assignments } = await dataset(req.user, q);
  const search = q.search?.toLowerCase();
  const matched = rows.filter(r => (!q.risk || r.risk === q.risk) &&
    (!search || [r.name, r.rollNumber].some(value => value?.toLowerCase().includes(search))));
  matched.sort((a,b) => {
    if (a.attendancePercentage == null || b.attendancePercentage == null) {
      return Number(a.attendancePercentage == null) - Number(b.attendancePercentage == null) || a.name.localeCompare(b.name);
    }
    return (a.attendancePercentage - b.attendancePercentage) * (q.sort === "highest" ? -1 : 1) || a.name.localeCompare(b.name);
  });
  return sendResponse(res, 200, "Attendance risk retrieved", {
    summary: summarizeRisk(rows), assignments: assignments.map(({subject, ...a}) => ({ ...a, subjectName: subject.name })),
    rows: matched.slice((q.page - 1) * 25, q.page * 25), totalPages: Math.ceil(matched.length / 25),
  });
}));

teacherRiskRoutes.post("/warnings", validate(warning), catchAsync(async (req, res) => {
  const { institutionId, id: senderId } = req.user;
  let sent;
  try {
    sent = await prisma.$transaction(async db => {
      const { rows } = await dataset(req.user, {
        assignmentIds: req.body.targets.map(t => t.assignmentId), studentIds: req.body.targets.map(t => t.studentId),
      }, db);
      const byKey = new Map(rows.map(row => [row.assignmentId + ":" + row.studentId, row]));
      const selected = req.body.targets.map(t => byKey.get(t.assignmentId + ":" + t.studentId));
      if (selected.some(r => !r || !priority.slice(0, 3).includes(r.risk))) throw new AppError("A selected student is outside your assignments or no longer at risk.", 422);
      const unique = new Map(selected.map(row => [row.studentId, row]));
      const recent = await db.notification.findMany({ where: { institutionId, senderId, type: "TEACHER_ATTENDANCE_WARNING",
        recipientId: { in: [...unique.keys()] }, createdAt: { gte: new Date(Date.now() - 7 * 86400000) } }, select: { recipientId: true } });
      const blocked = new Set(recent.map(r => r.recipientId));
      const data = [...unique.values()].filter(r => !blocked.has(r.studentId)).map(r => ({
        institutionId, senderId, recipientId: r.studentId, title: "Attendance warning",
        type: "TEACHER_ATTENDANCE_WARNING", body: "Please review your attendance and speak with your teacher about next steps.",
      }));
      return data.length ? (await db.notification.createMany({ data })).count : 0;
    }, { isolationLevel: "Serializable" });
  } catch (error) {
    if (error.code === "P2034") throw new AppError("A warning was sent concurrently. Refresh before retrying.", 409);
    throw error;
  }
  return sendResponse(res, 200, "Attendance warnings processed", { sent });
}));
