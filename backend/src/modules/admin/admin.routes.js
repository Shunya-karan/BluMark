import { adminFeesRoutes } from "../fees/fee.routes.js";

import AppError from "../../utils/AppError.js";
import { insightPolicy, resolveInsightPolicy } from "../students/attendanceInsights.js";
import prisma from "../../config/prisma.js";
import { z } from "zod";
import { createAuditLog } from "../../utils/auditLogger.js";
import catchAsync from "../../utils/catchAsync.js";
import sendResponse from "../../utils/apiResponse.js";
import { Router } from "express";

import authenticate from "../../middleware/authenticate.js";
import authorizeRoles from "../../middleware/authorize.js";
import validate from "../../middleware/validate.js";

import * as controller from "./admin.controller.js";

import {
  updateAdminProfileSchema,
  recentActivityQuerySchema,
  attendanceSessionsQuerySchema,
  sessionIdParamSchema,
} from "./admin.validation.js";

const router = Router();

router.use(
  authenticate,
  authorizeRoles("INSTITUTION_ADMIN"),
);

router.use("/fees", adminFeesRoutes);

// DASHBOARD
router.get("/dashboard", controller.dashboard);

router.get(
  "/dashboard/summary",
  controller.dashboardSummary,
);

router.get(
  "/dashboard/recent-activity",
  validate(recentActivityQuerySchema, "query"),
  controller.recentActivity,
);

router.patch("/institution", validate(z.object({
  name: z.string().trim().min(2).max(150),
  email: z.string().email().max(254).nullable(),
}).strict()), catchAsync(async (req,res) => {
  const institution = await prisma.$transaction(async tx => {
    const updated = await tx.institution.update({where:{id:req.user.institutionId},data:req.body,select:{name:true,email:true,code:true,type:true}});
    await createAuditLog({tx,institutionId:req.user.institutionId,actorId:req.user.id,action:"INSTITUTION_UPDATED",entityType:"Institution",entityId:req.user.institutionId});
    return updated;
  });
  return sendResponse(res,200,"Institution updated",institution);
}));

const attendancePolicySelection = {
  attendanceTargetPercent: true, attendanceCriticalGap: true, attendanceWarningMisses: true,
};
const attendancePercent = z.number().min(0.01).max(100).multipleOf(0.01).nullable();
const attendancePolicySchema = z.object({
  attendanceTargetPercent: attendancePercent.optional(),
  attendanceCriticalGap: attendancePercent.optional(),
  attendanceWarningMisses: z.number().int().min(1).max(100).nullable().optional(),
}).strict().refine((input) => Object.keys(input).length > 0);

router.get("/attendance/policy", catchAsync(async (req, res) => {
  const institution = await prisma.institution.findUnique({
    where: { id: req.user.institutionId }, select: attendancePolicySelection,
  });
  return sendResponse(res, 200, "Attendance policy", { overrides: institution, effective: resolveInsightPolicy(insightPolicy(), institution) });
}));

router.patch("/attendance/policy", validate(attendancePolicySchema), catchAsync(async (req, res) => {
  const { institutionId, id: actorId } = req.user;
  const institution = await prisma.$transaction(async (tx) => {
    const updated = await tx.institution.update({
      where: { id: institutionId }, data: req.body, select: attendancePolicySelection,
    });
    await createAuditLog({ tx, institutionId, actorId, action: "ATTENDANCE_POLICY_UPDATED", entityType: "Institution", entityId: institutionId });
    return updated;
  });
  return sendResponse(res, 200, "Attendance policy updated", { overrides: institution, effective: resolveInsightPolicy(insightPolicy(), institution) });
}));

const attendanceResourceParam = z.object({ id: z.uuid() });

function updateAttendanceConfiguration(model, entityType, field, schema) {
  return [validate(attendanceResourceParam, "params"), validate(schema), catchAsync(async (req, res) => {
    const { institutionId, id: actorId } = req.user;
    const id = req.params.id;
    await prisma.$transaction(async (tx) => {
      const result = await tx[model].updateMany({ where: { id, institutionId }, data: req.body });
      if (!result.count) throw new AppError("Resource not found", 404);
      await createAuditLog({ tx, institutionId, actorId, action: "ATTENDANCE_POLICY_UPDATED", entityType, entityId: id });
    });
    return sendResponse(res, 200, "Attendance configuration updated", { id, [field]: req.body[field] });
  })];
}

router.patch("/attendance/policy/subjects/:id", ...updateAttendanceConfiguration("subject", "Subject", "attendanceTargetPercent",
  z.object({ attendanceTargetPercent: attendancePercent }).strict()));
router.patch("/attendance/policy/timetable-slots/:id", ...updateAttendanceConfiguration("timetableSlot", "TimetableSlot", "attendanceKind",
  z.object({ attendanceKind: z.enum(["LECTURE", "PRACTICAL"]).nullable() }).strict()));

const correctionPolicySchema = z.object({
  attendanceCorrectionDays: z.number().int().min(1).max(90).nullable().optional(),
  attendanceCorrectionAllowExpired: z.boolean().nullable().optional(),
}).strict().refine((input) => Object.keys(input).length > 0);
router.patch("/attendance/correction-policy", validate(correctionPolicySchema), catchAsync(async (req, res) => {
  const { institutionId, id: actorId } = req.user;
  const policy = await prisma.$transaction(async (tx) => {
    const updated = await tx.institution.update({ where: { id: institutionId }, data: req.body,
      select: { attendanceCorrectionDays: true, attendanceCorrectionAllowExpired: true } });
    await createAuditLog({ tx, institutionId, actorId, action: "ATTENDANCE_CORRECTION_POLICY_UPDATED", entityType: "Institution", entityId: institutionId });
    return updated;
  });
  return sendResponse(res, 200, "Attendance correction policy updated.", policy);
}));

// ADMIN PROFILE
router.get("/profile", controller.getProfile);

router.patch(
  "/profile",
  validate(updateAdminProfileSchema),
  controller.updateProfile,
);

const reportQuery = z.object({
  from: z.iso.date(), to: z.iso.date(),
  group: z.enum(["daily","monthly","class","subject","student","low"]),
}).strict().refine(v => v.from <= v.to && Date.parse(v.to)-Date.parse(v.from) <= 366*86400000);
router.get("/reports/attendance",validate(reportQuery,"query"),catchAsync(async(req,res)=>{
  const {from,to,group}=req.query;
  const rows=await prisma.$queryRaw`
    WITH sessions AS (
      SELECT s.id,s.starts_at,s.institution_id,s.roster_captured,cs.class_id,cs.subject_id
      FROM attendance_sessions s JOIN class_subjects cs ON cs.id=s.class_subject_id AND cs.institution_id=s.institution_id
      WHERE s.institution_id=${req.user.institutionId}::uuid AND s.status IN ('COMPLETED','EXPIRED')
      AND s.starts_at>=${new Date(from)} AND s.starts_at<${new Date(Date.parse(to)+86400000)}
    ), expected AS (
      SELECT s.*,r.student_id FROM sessions s JOIN attendance_session_students r ON r.session_id=s.id AND r.institution_id=s.institution_id WHERE s.roster_captured
      UNION ALL
      SELECT s.*,e.student_id FROM sessions s JOIN enrollments e ON e.class_id=s.class_id AND e.institution_id=s.institution_id
      WHERE NOT s.roster_captured AND e.is_active AND e.enrolled_at<=s.starts_at
    ), marks AS (
      SELECT CASE ${group} WHEN 'daily' THEN to_char(e.starts_at AT TIME ZONE 'UTC','YYYY-MM-DD')
        WHEN 'monthly' THEN to_char(e.starts_at AT TIME ZONE 'UTC','YYYY-MM') WHEN 'class' THEN concat_ws(' · ',c.name,c.division,c.academic_year)
        WHEN 'subject' THEN concat_ws(' · ',sub.name,sub.code) ELSE concat_ws(' · ',p.full_name,sd.student_number) END AS label,
        CASE ${group} WHEN 'class' THEN c.id WHEN 'subject' THEN sub.id WHEN 'student' THEN p.id WHEN 'low' THEN p.id END AS group_id,
        coalesce(ar.status::text,'ABSENT') AS status
      FROM expected e JOIN classes c ON c.id=e.class_id JOIN subjects sub ON sub.id=e.subject_id JOIN profiles p ON p.id=e.student_id
      LEFT JOIN student_details sd ON sd.profile_id=p.id
      LEFT JOIN attendance_records ar ON ar.session_id=e.id AND ar.student_id=e.student_id AND ar.institution_id=e.institution_id
    ) SELECT label, count(*) FILTER(WHERE status='PRESENT')::int AS present,count(*) FILTER(WHERE status='ABSENT')::int AS absent,
       count(*) FILTER(WHERE status='LATE')::int AS late,count(*) FILTER(WHERE status='EXCUSED')::int AS excused,
       round(100.0 * count(*) FILTER(WHERE status<>'ABSENT')/count(*),2)::float8 AS rate
      FROM marks GROUP BY group_id,label ORDER BY label
  `;
  return sendResponse(res,200,"Attendance report",{rows:group==="low"?rows.filter(r=>r.rate<75):rows});
}));
// ATTENDANCE
router.get(
  "/attendance/sessions",
  validate(attendanceSessionsQuerySchema, "query"),
  controller.listAttendanceSessions,
);

router.get(
  "/attendance/sessions/:sessionId",
  validate(sessionIdParamSchema, "params"),
  controller.getAttendanceSessionDetails,
);

export default router;

