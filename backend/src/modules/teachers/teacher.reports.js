import { Router } from "express";
import { rateLimit } from "express-rate-limit";
import { z } from "zod";
import prisma from "../../config/prisma.js";
import AppError from "../../utils/AppError.js";
import catchAsync from "../../utils/catchAsync.js";
import sendResponse from "../../utils/apiResponse.js";
import validate from "../../middleware/validate.js";
import { dataset } from "./teacher.risk.js";
import { writePdf, writeXlsx } from "./teacher.report-files.js";

export const reportTypes = {
  daily: "Daily attendance", session: "Individual session attendance", weekly: "Weekly attendance",
  monthly: "Monthly attendance", custom: "Custom range attendance", subject: "Subject attendance",
  student: "Student attendance", defaulter: "Attendance defaulters", lecture: "Lecture attendance",
  practical: "Practical attendance", correction: "Attendance corrections",
};
const assignmentId = z.uuid();
const base = z.object({
  assignmentId, type: z.enum(Object.keys(reportTypes)), from: z.iso.date(), to: z.iso.date(),
  sessionId: z.uuid().optional(), studentId: z.uuid().optional(),
  kind: z.enum(["LECTURE", "PRACTICAL", "UNCLASSIFIED"]).optional(),
  status: z.enum(["PRESENT", "ABSENT", "LATE", "EXCUSED", "UNMARKED"]).optional(),
  format: z.enum(["xlsx", "pdf"]).default("xlsx"),
}).strict();
export const reportQuery = base.superRefine((input, ctx) => {
  const days = (Date.parse(input.to) - Date.parse(input.from)) / 86400000 + 1;
  const limit = { daily: 1, weekly: 7, monthly: 31 }[input.type] ?? 93;
  const forceKind = { lecture: "LECTURE", practical: "PRACTICAL" }[input.type];
  if (days < 1 || days > limit || input.to > new Date().toISOString().slice(0, 10)) {
    ctx.addIssue({ code: "custom", path: ["to"], message: "Invalid date range for this report." });
  }
  if ((input.type === "session") !== Boolean(input.sessionId)) {
    ctx.addIssue({ code: "custom", path: ["sessionId"], message: "Select a session for an individual session report." });
  }
  if (input.type === "student" && !input.studentId) {
    ctx.addIssue({ code: "custom", path: ["studentId"], message: "Select a student for an individual student report." });
  }
  if ((forceKind && input.kind && input.kind !== forceKind) || (input.type === "correction" && input.status)) {
    ctx.addIssue({ code: "custom", path: ["kind"], message: "This filter is not available for the selected report." });
  }
});

const assignmentSelect = {
  id: true, classId: true, subjectId: true,
  schoolClass: { select: { name: true, division: true, academicYear: true } },
  subject: { select: { name: true, attendanceTargetPercent: true } },
  teacher: { select: { fullName: true } },
  institution: { select: { name: true } },
};
const scope = user => ({ institutionId: user.institutionId, teacherId: user.id });
const className = assignment => [assignment.schoolClass.name, assignment.schoolClass.division].filter(Boolean).join(" ");

export async function buildReport(user, query, db = prisma) {
  const assignment = await db.classSubject.findFirst({ where: { ...scope(user), id: query.assignmentId }, select: assignmentSelect });
  if (!assignment) throw new AppError("Assigned class and subject not found.", 404);
  const kind = { lecture: "LECTURE", practical: "PRACTICAL" }[query.type] ?? query.kind;
  const { rows, sessions, policy } = await dataset(user, {
    ...query, classId: assignment.classId, subjectId: assignment.subjectId, assignmentIds: [assignment.id], kind, report: true,
  }, db);
  if (query.sessionId && (!sessions.length || (kind && (sessions[0].timetableSlot?.attendanceKind ?? "UNCLASSIFIED") !== kind))) {
    throw new AppError("Eligible session not found in this assignment and range.", 404);
  }
  const selected = query.type === "defaulter"
    ? rows.filter(row => ["CRITICAL", "AT_RISK"].includes(row.risk)) : rows;
  const corrections = query.type !== "correction" ? null : await db.attendanceCorrectionRequest.findMany({
    where: { institutionId: user.institutionId, ...(query.studentId && { studentId: query.studentId }),
      session: { ...scope(user), classSubjectId: assignment.id, id: { in: sessions.filter(s =>
        !kind || (s.timetableSlot?.attendanceKind ?? "UNCLASSIFIED") === kind).map(s => s.id) } } },
    select: { studentId: true, status: true, originalStatus: true, requestedStatus: true, createdAt: true, reviewedAt: true,
      session: { select: { startsAt: true } }, student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } } },
    orderBy: [{ createdAt: "desc" }, { id: "asc" }], take: 20001,
  });
  if (corrections?.length > 20000) throw new AppError("Choose a shorter date range.", 422);
  const target = Number(assignment.subject.attendanceTargetPercent ?? policy.targetPercent);
  return {
    title: reportTypes[query.type], institution: assignment.institution.name, teacher: assignment.teacher.fullName,
    className: className(assignment), subjectName: assignment.subject.name, period: assignment.schoolClass.academicYear,
    from: query.from, to: query.to, generatedAt: new Date(), status: query.status, corrections, rows: selected,
    policyText: "Target " + target + "%. Present, late and excused count as attended. Eligible unmarked sessions count as absent.",
  };
}

export const teacherReportRoutes = Router();
const limiter = rateLimit({ windowMs: 60_000, limit: 12, standardHeaders: "draft-8", legacyHeaders: false,
  keyGenerator: req => req.user.institutionId + ":" + req.user.id });
teacherReportRoutes.use(limiter, (_req, res, next) => {
  res.setHeader("Cache-Control", "private, no-store");
  next();
});
teacherReportRoutes.get("/options", validate(z.object({ assignmentId: assignmentId.optional() }).strict(), "query"), catchAsync(async (req, res) => {
  const { assignmentId } = req.query;
  const assignments = await prisma.classSubject.findMany({ where: { ...scope(req.user), ...(assignmentId && { id: assignmentId }) }, select: assignmentSelect, take: 500 });
  if (assignmentId && !assignments.length) throw new AppError("Assigned class and subject not found.", 404);
  const sessions = assignmentId ? await prisma.attendanceSession.findMany({
    where: { ...scope(req.user), classSubjectId: assignmentId, startsAt: { lte: new Date() },
      OR: [{ status: { in: ["COMPLETED", "EXPIRED"] } }, { status: "ACTIVE", expiresAt: { lte: new Date() } }] },
    select: { id: true, startsAt: true, timetableSlot: { select: { attendanceKind: true } } }, orderBy: { startsAt: "desc" }, take: 100,
  }) : [];
  const students = assignmentId ? await prisma.enrollment.findMany({
    where: { institutionId: req.user.institutionId, classId: assignments[0].classId, isActive: true },
    select: { studentId: true, student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } } },
    orderBy: { student: { fullName: "asc" } }, take: 1000,
  }) : [];
  return sendResponse(res, 200, "Report options", { students: students.map(row => ({
    id: row.studentId, name: row.student.fullName, rollNumber: row.student.studentDetails?.studentNumber,
  })), assignments: assignments.map(a => ({
    id: a.id, classId: a.classId, className: className(a), subjectName: a.subject.name, period: a.schoolClass.academicYear,
  })), sessions });
}));
teacherReportRoutes.get("/preview", validate(reportQuery, "query"), catchAsync(async (req, res) => {
  const report = await buildReport(req.user, req.query);
  const entries = report.corrections ?? report.rows;
  const recordCount = report.corrections?.length ?? report.rows.reduce((count, row) =>
    count + row.history.reduce((subtotal, item) =>
      subtotal + Number(!report.status || report.status === item.recordedStatus), 0), 0);
  return sendResponse(res, 200, "Report preview", {
    title: report.title, policy: report.policyText,
    students: new Set(entries.map(row => row.studentId)).size,
    recordCount,
  });
}));
teacherReportRoutes.get("/download", validate(reportQuery, "query"), catchAsync(async (req, res) => {
  const report = await buildReport(req.user, req.query);
  const format = req.query.format;
  const name = "blumark-" + req.query.type + "-" + req.query.to + "." + format;
  res.attachment(name);
  res.type(format === "pdf" ? "application/pdf" : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
  await (format === "pdf" ? writePdf(report, res) : writeXlsx(report, res));
}));
