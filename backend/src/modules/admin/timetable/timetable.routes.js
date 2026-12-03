import { Router } from "express";
import { randomUUID } from "node:crypto";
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

async function writeSlot(tx, user, input, slotId, classId) {
  const { institutionId, id: adminId } = user;
  const { classSubjectId, weekday, room } = input;
  const startTime = asTime(input.startTime);
  const endTime = asTime(input.endTime);
  const assignment = await tx.classSubject.findFirst({
    where: { id: classSubjectId, institutionId, schoolClass: { isActive: true }, subject: { isActive: true }, teacher: { isActive: true, role: "TEACHER" } },
    select: { classId: true, teacherId: true },
  });
  if (!assignment || (classId && assignment.classId !== classId)) {
    throw new AppError("Active class and teacher assignment not found for this class", 404);
  }
  if (slotId) {
    const existing = await tx.timetableSlot.findFirst({ where: { id: slotId, institutionId, isActive: true } });
    if (!existing) throw new AppError("Timetable slot not found", 404);
  }
  const conflict = await tx.timetableSlot.findFirst({
    where: {
      institutionId, isActive: true, weekday,
      ...(slotId ? { id: { not: slotId } } : {}),
      startTime: { lt: endTime }, endTime: { gt: startTime },
      classSubject: { OR: [{ classId: assignment.classId }, { teacherId: assignment.teacherId }] },
    },
  });
  if (conflict) throw new AppError("The class or teacher already has a timetable slot during this time.", 409);
  const data = { classSubjectId, weekday, startTime, endTime, room: room || null };
  const result = slotId
    ? await tx.timetableSlot.update({ where: { id: slotId }, data, select: selection })
    : await tx.timetableSlot.create({ data: { ...data, institutionId }, select: selection });
  await createAuditLog({ tx, institutionId, actorId: adminId, action: slotId ? "TIMETABLE_UPDATED" : "TIMETABLE_CREATED", entityType: "TIMETABLE_SLOT", entityId: result.id });
  return result;
}

async function saveSlot(req, res) {
  const slot = await prisma.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM institutions WHERE id = ${req.user.institutionId}::uuid FOR UPDATE`;
    return writeSlot(tx, req.user, req.body, req.params.id);
  });
  return sendResponse(res, req.params.id ? 200 : 201, "Timetable saved", slot);
}

const bulkSchema = z.object({ classId: uuid, slots: z.array(slotSchema).min(1).max(100) }).strict();
router.post("/timetable/bulk", validate(bulkSchema), catchAsync(async (req, res) => {
  const { institutionId, id: adminId } = req.user;
  const { classId, slots: inputs } = req.body;
  const slots = await prisma.$transaction(async (tx) => {
    await tx.$queryRaw`SELECT id FROM institutions WHERE id = ${institutionId}::uuid FOR UPDATE`;

    const assignments = await tx.classSubject.findMany({
      where: {
        id: { in: [...new Set(inputs.map((slot) => slot.classSubjectId))] },
        institutionId, classId,
        schoolClass: { isActive: true },
        subject: { isActive: true },
        teacher: { isActive: true, role: "TEACHER" },
      },
      select: { id: true, teacherId: true },
    });
    const assignmentsById = new Map(assignments.map((assignment) => [assignment.id, assignment]));
    const teacherIds = [...new Set(assignments.map((assignment) => assignment.teacherId))];
    const existingSlots = await tx.timetableSlot.findMany({
      where: {
        institutionId, isActive: true,
        weekday: { in: [...new Set(inputs.map((slot) => slot.weekday))] },
        classSubject: { OR: [{ classId }, { teacherId: { in: teacherIds } }] },
      },
      select: { weekday: true, startTime: true, endTime: true, classSubject: { select: { classId: true, teacherId: true } } },
    });
    const planned = [];
    for (const [index, input] of inputs.entries()) {
      const assignment = assignmentsById.get(input.classSubjectId);
      if (!assignment) throw new AppError(`Slot ${index + 1}: Active class and teacher assignment not found for this class.`, 404);

      const startTime = asTime(input.startTime);
      const endTime = asTime(input.endTime);
      const conflict = [...existingSlots, ...planned].some((other) =>
        other.weekday === input.weekday &&
        other.startTime < endTime && other.endTime > startTime &&
        (other.classSubject.classId === classId || other.classSubject.teacherId === assignment.teacherId),
      );
      if (conflict) throw new AppError(`Slot ${index + 1}: The class or teacher already has a timetable slot during this time.`, 409);

      planned.push({
        id: randomUUID(), institutionId, classSubjectId: input.classSubjectId,
        weekday: input.weekday, startTime, endTime, room: input.room || null,
        classSubject: { classId, teacherId: assignment.teacherId },
      });
    }

    const records = planned.map(({ classSubject, ...slot }) => slot);
    await tx.timetableSlot.createMany({ data: records });
    await tx.auditLog.createMany({
      data: records.map((slot) => ({
        institutionId, actorId: adminId, action: "TIMETABLE_CREATED",
        entityType: "TIMETABLE_SLOT", entityId: slot.id, details: {},
      })),
    });
    return records;
  }, { timeout: 30000, maxWait: 10000 });
  return sendResponse(res, 201, "Timetable slots saved", { slots });
}));

router.post("/timetable", validate(slotSchema), catchAsync(saveSlot));
router.patch("/timetable/:id", validate(idSchema, "params"), validate(slotSchema), catchAsync(saveSlot));
export default router;
