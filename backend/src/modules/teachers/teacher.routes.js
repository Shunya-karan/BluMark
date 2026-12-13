import { teacherReportRoutes } from "./teacher.reports.js";
import { teacherRiskRoutes } from "./teacher.risk.js";
import { teacherCorrections } from "../attendanceCorrections/correction.routes.js";

import { Router } from "express";
import { rateLimit } from "express-rate-limit";
import { notificationsSchema, notificationParamSchema } from "../students/student.validation.js";

import * as controller from "./teacher.controller.js";

import authenticate from "../../middleware/authenticate.js";
import authorizeRoles from "../../middleware/authorize.js";
import validate from "../../middleware/validate.js";
import uploadStudyMaterial from "../../middleware/studyMaterialUpload.js";
import {
  profileUpdateSchema,
  classParamSchema,
  classStudentParamSchema,
  classSubjectParamSchema,
  studentDirectoryQuerySchema,
  attendanceHistoryQuerySchema,
  attendanceSessionParamSchema,
  sessionAttendanceQuerySchema,
  timetableWeekdaySchema,
  studyMaterialParamSchema,
  studyMaterialQuerySchema,
  createAttendanceSessionSchema,
  attendanceRecordParamSchema,
  manualAttendanceSchema,
  correctAttendanceSchema,
  bulkManualAttendanceSchema,
  bleAttendanceSchema,
  bleCredentialSchema,
  bleProofSchema,
bulkUpdateAttendanceSchema,
createStudyMaterialSchema,
updateStudyMaterialSchema,
studyMaterialManagementParamSchema,
} from "./teacher.validation.js";

const router = Router();
const verifiedLimit = (limit) => rateLimit({
  windowMs: 60_000,
  limit,
  keyGenerator: (req) => req.user.id,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { success: false, message: "Too many verified attendance requests. Try again shortly." },
});

// TEACHER AUTHORIZATION

router.use(authenticate, authorizeRoles("TEACHER"));
router.use("/attendance/risk", teacherRiskRoutes);
router.use("/attendance/reports", teacherReportRoutes);

router.use("/attendance/correction-requests", teacherCorrections);

router.get("/notifications", validate(notificationsSchema, "query"), controller.notifications);
router.patch("/notifications/read-all", controller.readAllNotifications);
router.patch("/notifications/:notificationId/read", validate(notificationParamSchema, "params"), controller.readNotification);


// TEACHER DASHBOARD

router.get("/dashboard", controller.dashboard);

router.get(
  "/dashboard/summary",
  controller.dashboardSummary,
);

router.get(
  "/dashboard/today-schedule",
  controller.todaySchedule,
);

router.get(
  "/dashboard/attendance-summary",
  controller.attendanceSummary,
);

router.get(
  "/dashboard/recent-activity",
  controller.recentActivity,
);

// TEACHER PROFILE

router.get("/profile", controller.getProfile);

router.patch(
  "/profile",
  validate(profileUpdateSchema),
  controller.updateProfile,
);

router.get(
  "/profile/department",
  controller.department,
);

router.get(
  "/profile/subjects",
  controller.subjects,
);

// ASSIGNED CLASSES

router.get(
  "/classes",
  controller.assignedClasses,
);

router.get(
  "/classes/:classId",
  validate(classParamSchema, "params"),
  controller.assignedClass,
);

// CLASS SUBJECTS

router.get(
  "/classes/:classId/subjects",
  validate(classParamSchema, "params"),
  controller.classSubjects,
);

router.get(
  "/classes/:classId/subjects/:subjectId",
  validate(classSubjectParamSchema, "params"),
  controller.classSubject,
);

// CLASS STATISTICS

router.get(
  "/classes/:classId/statistics",
  validate(classParamSchema, "params"),
  controller.classStatistics,
);

// STUDENT DIRECTORY

// Paginated and searchable student directory.
// Keep this route separate from the existing /students endpoint.

router.get(
  "/classes/:classId/students/directory",
  validate(classParamSchema, "params"),
  validate(studentDirectoryQuerySchema, "query"),
  controller.classStudentDirectory,
);

// Existing complete student list
router.get(
  "/classes/:classId/students",
  validate(classParamSchema, "params"),
  controller.classStudents,
);

// Existing individual student details
router.get(
  "/classes/:classId/students/:studentId",
  validate(classStudentParamSchema, "params"),
  controller.classStudent,
);

// ATTENDANCE HISTORY

router.get(
  "/attendance/history",
  validate(attendanceHistoryQuerySchema, "query"),
  controller.attendanceHistory,
);

router.get(
  "/attendance/sessions/:sessionId",
  validate(attendanceSessionParamSchema, "params"),
  controller.attendanceSessionDetails,
);

router.get(
  "/attendance/sessions/:sessionId/records",
  validate(attendanceSessionParamSchema, "params"),
  validate(sessionAttendanceQuerySchema, "query"),
  controller.sessionAttendanceRecords,
);

// TEACHER TIMETABLE

router.get(
  "/timetable",
  controller.weeklyTimetable,
);

router.get(
  "/timetable/day/:weekday",
  validate(timetableWeekdaySchema, "params"),
  controller.timetableByWeekday,
);

//  STUDY MATERIALS

router.get(
  "/study-materials",
  validate(studyMaterialQuerySchema, "query"),
  controller.studyMaterials,
);

router.get(
  "/study-materials/:materialId",
  validate(studyMaterialParamSchema, "params"),
  controller.studyMaterialDetails,
);
// ATTENDANCE SESSION MANAGEMENT

router.post(
  "/attendance/sessions",
  validate(createAttendanceSessionSchema),
  controller.createAttendanceSession,
);

// END ATTENDANCE SESSION
router.patch(
  "/attendance/sessions/:sessionId/end",
  validate(attendanceSessionParamSchema, "params"),
  controller.endAttendanceSession,
);

// GET LIVE ATTENDANCE SESSION
router.get(
  "/attendance/sessions/:sessionId/live",
  validate(attendanceSessionParamSchema, "params"),
  controller.getLiveAttendanceSession,
);

// TEACHER ATTENDANCE OPERATIONS

// Manually mark a student's attendance.
router.post(
  "/attendance/sessions/:sessionId/records/manual",
  validate(attendanceSessionParamSchema, "params"),
  validate(manualAttendanceSchema),
  controller.manuallyMarkStudentAttendance,
);

// ======================================================
// BULK ATTENDANCE ROUTES
// ======================================================

// Bulk mark attendance.
router.post(
  "/attendance/sessions/:sessionId/records/bulk",
  validate(attendanceSessionParamSchema, "params"),
  validate(bulkManualAttendanceSchema),
  controller.bulkMarkStudentsAttendance,
);

// Bulk update attendance.
router.patch(
  "/attendance/sessions/:sessionId/records/bulk",
  validate(attendanceSessionParamSchema, "params"),
  validate(bulkUpdateAttendanceSchema),
  controller.bulkUpdateStudentAttendance,
);

// Keep the parameter route after the literal bulk route.
router.patch(
  "/attendance/sessions/:sessionId/records/:recordId",
  validate(attendanceRecordParamSchema, "params"),
  validate(correctAttendanceSchema),
  controller.correctStudentAttendance,
);

router.post(
  "/attendance/sessions/:sessionId/records/ble",
  validate(attendanceSessionParamSchema, "params"),
  validate(bleAttendanceSchema),
  controller.recordBleAttendance,
);

router.post(
  "/attendance/sessions/:sessionId/ble-credential",
  verifiedLimit(10),
  validate(attendanceSessionParamSchema, "params"),
  validate(bleCredentialSchema),
  controller.issueBleSessionCredential,
);

router.post(
  "/attendance/sessions/:sessionId/records/ble-verified",
  verifiedLimit(180),
  validate(attendanceSessionParamSchema, "params"),
  validate(bleProofSchema),
  controller.recordVerifiedBleAttendance,
);

// Get all students with their attendance status.
router.get(
  "/attendance/sessions/:sessionId/attendance",
  validate(attendanceSessionParamSchema, "params"),
  controller.getTeacherSessionAttendanceRoster,
);

// STUDY MATERIAL MANAGEMENT ROUTES

// Upload study material.
router.post(
  "/study-materials",
  uploadStudyMaterial.single("file"),
  validate(createStudyMaterialSchema),
  controller.uploadStudyMaterial,
);

// Update title, description or replace file.
router.patch(
  "/study-materials/:materialId",
  validate(studyMaterialManagementParamSchema, "params"),
  uploadStudyMaterial.single("file"),
  validate(updateStudyMaterialSchema),
  controller.updateTeacherStudyMaterial,
);

// Delete study material.
router.delete(
  "/study-materials/:materialId",
  validate(studyMaterialManagementParamSchema, "params"),
  controller.deleteTeacherStudyMaterial,
);

// Generate a temporary private download URL.
router.get(
  "/study-materials/:materialId/download",
  validate(studyMaterialManagementParamSchema, "params"),
  controller.getTeacherStudyMaterialDownloadUrl,
);
export default router;

