import { Router } from "express";
import { z } from "zod";
import { rateLimit } from "express-rate-limit";
import validate from "../../middleware/validate.js";
import catchAsync from "../../utils/catchAsync.js";
import sendResponse from "../../utils/apiResponse.js";
import * as service from "./correction.service.js";
import { listRequests } from "./correction.repository.js";

const id = z.object({ id: z.uuid() });
const plainText = (minimum) => z.string().trim().min(minimum).max(1000)
  .refine((text) => !/[\x00-\x08\x0b-\x1f\x7f\u202a-\u202e\u2066-\u2069]/u.test(text)
    && (text.match(/[\p{L}\p{N}]/gu) ?? []).length >= minimum / 2);
const list = z.object({
  page: z.coerce.number().int().min(1).max(10000).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
  status: z.enum(["PENDING", "APPROVED", "REJECTED", "CANCELLED"]).optional(),
  subjectId: z.uuid().optional(),
  from: z.iso.datetime({ offset: true }).transform((value) => new Date(value)).optional(),
  to: z.iso.datetime({ offset: true }).transform((value) => new Date(value)).optional(),
  search: z.string().trim().min(1).max(80).optional(),
}).strict().refine(({ from, to }) => !from || !to || from <= to);
const submission = z.object({
  sessionId: z.uuid(), requestedStatus: z.enum(service.requestedStatuses), reason: plainText(15),
}).strict();
const decision = z.object({
  decision: z.enum(["APPROVED", "REJECTED"]), reviewerRemarks: plainText(5),
}).strict();

function sharedRoutes() {
  const router = Router();
  router.get("/", validate(list, "query"), catchAsync(async (req, res) =>
    sendResponse(res, 200, "Attendance requests retrieved.", await listRequests(req.user, req.query))));
  router.get("/:id", validate(id, "params"), catchAsync(async (req, res) =>
    sendResponse(res, 200, "Attendance request retrieved.", await service.getRequest(req.user, req.params.id))));
  return router;
}

export const studentCorrections = sharedRoutes();
const submissionLimit = rateLimit({
  windowMs: 60 * 60 * 1000, limit: 12,
  keyGenerator: (req) => req.user.institutionId + ":" + req.user.id,
  standardHeaders: "draft-7", legacyHeaders: false,
});
studentCorrections.post("/", submissionLimit, validate(submission), catchAsync(async (req, res) =>
  sendResponse(res, 201, "Attendance request submitted.", await service.submit(req.user, req.body))));
studentCorrections.patch("/:id/cancel", validate(id, "params"), catchAsync(async (req, res) =>
  sendResponse(res, 200, "Attendance request cancelled.", await service.cancel(req.user, req.params.id))));

export const teacherCorrections = sharedRoutes();
teacherCorrections.patch("/:id/review", validate(id, "params"), validate(decision), catchAsync(async (req, res) =>
  sendResponse(res, 200, "Attendance request reviewed.", await service.review(req.user, req.params.id, req.body))));
