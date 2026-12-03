import { Router } from "express";
import { z } from "zod";
import prisma from "../../../config/prisma.js";
import authenticate from "../../../middleware/authenticate.js";
import authorizeRoles from "../../../middleware/authorize.js";
import validate from "../../../middleware/validate.js";
import catchAsync from "../../../utils/catchAsync.js";
import AppError from "../../../utils/AppError.js";
import sendResponse from "../../../utils/apiResponse.js";
import { createAuditLog } from "../../../utils/auditLogger.js";

const router = Router();
const uuid = z.string().uuid();
const time = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/);
const slotSchema = z.object({
  classSubjectId: uuid,
  weekday: z.number().int().min(1).max(7),
  startTime: time,
  endTime: time,
  room: z.string().trim().max(100).nullable().optional(),
}).strict().refine((data) => data.endTime > data.startTime, {
  message: "End time must be after start time",
  path: ["endTime"],
});
const querySchema = z.object({ classId: uuid }).strict();
const idSchema = z.object({ id: uuid }).strict();
const selection = {
  id: true, classSubjectId: true, weekday: true, startTime: true, endTime: true, room: true,
  classSubject: { select: {
    classId: true, teacherId: true,
    subject: { select: { name: true, code: true } },
    teacher: { select: { fullName: true } },
  } },
};
const asTime = (value) => new Date(`1970-01-01T${value}:00.000Z`);

router.use(authenticate, authorizeRoles("INSTITUTION_ADMIN"));

router.get("/timetable", validate(querySchema, "query"), catchAsync(async (req, res) => {
  const slots = await prisma.timetableSlot.findMany({
    where: { institutionId: req.user.institutionId, isActive: true, classSubject: { classId: req.query.classId } },
    select: selection,
    orderBy: [{ weekday: "asc" }, { startTime: "asc" }],
  });
  return sendResponse(res, 200, "Timetable retrieved", { slots });
}));

async function saveSlot(req, res) {
  const { institutionId, id: adminId } = req.user;
  const { classSubjectId, weekday, room } = req.body;
  const startTime = asTime(req.body.startTime);
  const endTime = asTime(req.body.endTime);
  const slot = await prisma.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM institutions WHERE id = ${institutionId}::uuid FOR UPDATE`;
    const assignment = await tx.classSubject.findFirst({
      where: { id: classSubjectId, institutionId, schoolClass: { isActive: true }, subject: { isActive: true }, teacher: { isActive: true, role: "TEACHER" } },
      select: { classId: true, teacherId: true },
    });
    if (!assignment) throw new AppError("Active class and teacher assignment not found", 404);
    if (req.params.id) {
      const existing = await tx.timetableSlot.findFirst({ where: { id: req.params.id, institutionId, isActive: true } });
      if (!existing) throw new AppError("Timetable slot not found", 404);
    }
    const conflict = await tx.timetableSlot.findFirst({
      where: {
        institutionId, isActive: true, weekday,
        ...(req.params.id ? { id: { not: req.params.id } } : {}),
        startTime: { lt: endTime }, endTime: { gt: startTime },
        classSubject: { OR: [{ classId: assignment.classId }, { teacherId: assignment.teacherId }] },
      },
    });
    if (conflict) throw new AppError("The class or teacher already has a timetable slot during this time.", 409);
    const data = { classSubjectId, weekday, startTime, endTime, room: room || null };
    const result = req.params.id
      ? await tx.timetableSlot.update({ where: { id: req.params.id }, data, select: selection })
      : await tx.timetableSlot.create({ data: { ...data, institutionId }, select: selection });
    await createAuditLog({ tx, institutionId, actorId: adminId, action: req.params.id ? "TIMETABLE_UPDATED" : "TIMETABLE_CREATED", entityType: "TIMETABLE_SLOT", entityId: result.id });
    return result;
  });
  return sendResponse(res, req.params.id ? 200 : 201, "Timetable saved", slot);
}

router.post("/timetable", validate(slotSchema), catchAsync(saveSlot));
router.patch("/timetable/:id", validate(idSchema, "params"), validate(slotSchema), catchAsync(saveSlot));
export default router;
