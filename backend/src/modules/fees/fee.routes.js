import { feeCollectionReport, exportCollections } from "./fee.reports.js";
import { feeDashboard } from "./fee.dashboard.js";
import { createReceipt } from "./fee.receipts.js";
import { Router } from "express";
import { rateLimit } from "express-rate-limit";
import { z } from "zod";
import validate from "../../middleware/validate.js";
import catchAsync from "../../utils/catchAsync.js";
import sendResponse from "../../utils/apiResponse.js";
import * as fees from "./fee.service.js";

const uuid = z.uuid();
const ids = z.object({ id: uuid });
const amount = z.number().int().positive().max(2_147_483_647);
const string = (max) => z.string().trim().min(1).max(max);
const searchString = z.string().trim().max(120).optional();
const page = z.coerce.number().int().min(1).max(1000).default(1);
const limit = z.coerce.number().int().min(1).max(100).default(20);
const boolQuery = z
  .enum(["true", "false"])
  .transform((value) => value === "true")
  .optional();
const distinct = (key) => (rows) => new Set(rows.map(key)).size === rows.length;

const paymentMethodEnum = z.enum(["CASH", "UPI", "BANK_TRANSFER", "CHEQUE", "DEMAND_DRAFT", "OTHER"]);
const paymentStatusEnum = z.enum(["PENDING_CLEARANCE", "CONFIRMED", "REVERSED"]);

const index = z
  .object({
    studentId: uuid.optional(),
    classId: uuid.optional(),
    academicYear: string(50).optional(),
    status: z.enum(["UNPAID", "PARTIALLY_PAID", "PAID"]).optional(),
    overdueOnly: boolQuery,
    search: searchString,
    sort: z.enum(["name_asc", "name_desc", "outstanding_desc", "due_asc", "assigned_desc"]).default("assigned_desc"),
    page,
    limit,
  })
  .strict();

const studentAccountsQuery = z
  .object({
    classId: uuid.optional(),
    academicYear: string(50).optional(),
    status: z.enum(["UNASSIGNED", "UNPAID", "PARTIALLY_PAID", "PAID"]).optional(),
    overdueOnly: boolQuery,
    search: searchString,
    sort: z.enum(["name_asc", "name_desc", "outstanding_desc", "due_asc"]).default("name_asc"),
    page,
    limit,
  })
  .strict();

const structuresQuery = z
  .object({
    search: searchString,
    classId: uuid.optional(),
    academicYear: string(50).optional(),
    status: z.enum(["DRAFT", "PUBLISHED", "ARCHIVED"]).optional(),
  })
  .strict();

const structureStudentsQuery = z
  .object({
    search: searchString,
    page,
    limit,
  })
  .strict();

const adminPaymentsQuery = z
  .object({
    from: z.iso.date().optional(),
    to: z.iso.date().optional(),
    academicYear: string(50).optional(),
    classId: uuid.optional(),
    studentId: uuid.optional(),
    method: paymentMethodEnum.optional(),
    status: paymentStatusEnum.optional(),
    search: searchString,
    page,
    limit,
  })
  .strict();

const outstandingQuery = z
  .object({
    classId: uuid.optional(),
    academicYear: string(50).optional(),
    overdueOnly: boolQuery,
    search: searchString,
    page,
    limit,
  })
  .strict();

const receiptsQuery = z
  .object({
    search: searchString,
    academicYear: string(50).optional(),
    classId: uuid.optional(),
    status: paymentStatusEnum.optional(),
    page,
    limit,
  })
  .strict();

const mine = z.object({ academicYear: string(50).optional(), page }).strict();
const studentPaymentsQuery = z
  .object({
    academicYear: string(50).optional(),
    status: paymentStatusEnum.optional(),
    page,
  })
  .strict();

const category = z
  .object({
    name: string(100),
    code: z
      .string()
      .trim()
      .toUpperCase()
      .regex(/^[A-Z0-9_-]{1,40}$/),
  })
  .strict();

const structure = z
  .object({
    classId: uuid,
    name: string(120),
    description: string(1000).optional(),
    effectiveOn: z.iso.date(),
    items: z
      .array(
        z
          .object({
            categoryId: uuid,
            label: string(160),
            amountMinor: amount,
            mandatory: z.boolean().default(true),
          })
          .strict()
      )
      .min(1)
      .max(25),
    schedule: z
      .array(z.object({ label: string(120), dueOn: z.iso.date(), amountMinor: amount }).strict())
      .min(1)
      .max(24),
  })
  .strict();

const assignment = z
  .object({
    structureId: uuid,
    studentIds: z.array(uuid).min(1).max(100).refine(distinct((id) => id), "Select each student only once"),
  })
  .strict();

const payment = z
  .object({
    assignmentId: uuid,
    idempotencyKey: uuid,
    amountMinor: amount,
    paidOn: z.iso.date(),
    method: paymentMethodEnum,
    reference: string(100).optional(),
    remarks: string(500).optional(),
    allocations: z
      .array(z.object({ installmentId: uuid, amountMinor: amount }).strict())
      .min(1)
      .max(24)
      .refine(distinct((row) => row.installmentId), "Select each installment only once"),
  })
  .strict()
  .refine((row) => !["UPI", "BANK_TRANSFER", "CHEQUE", "DEMAND_DRAFT"].includes(row.method) || row.reference, {
    path: ["reference"],
    message: "A payment reference is required",
  });

const adjustment = z
  .object({
    assignmentId: uuid,
    installmentId: uuid,
    amountMinor: amount,
    kind: z.enum(["SCHOLARSHIP", "DISCOUNT", "CONCESSION", "WAIVER", "CHARGE"]),
    reason: z.string().trim().min(5).max(500),
  })
  .strict();

const reversal = z.object({ reason: z.string().trim().min(5).max(500) }).strict();

const report = z
  .object({
    from: z.iso.date(),
    to: z.iso.date(),
    classId: uuid.optional(),
    studentId: uuid.optional(),
    academicYear: string(50).optional(),
    method: payment.shape.method.optional(),
    status: paymentStatusEnum.optional(),
    format: z.enum(["pdf", "xlsx"]).default("xlsx"),
  })
  .strict()
  .refine(({ from, to }) => from <= to && Date.parse(to) - Date.parse(from) <= 365 * 86400000, {
    path: ["to"],
    message: "Choose an ordered date range of 366 days or less",
  });

const limits = () =>
  rateLimit({
    windowMs: 60_000,
    limit: 60,
    standardHeaders: "draft-8",
    legacyHeaders: false,
    keyGenerator: ({ user }) => user.institutionId + ":" + user.id,
    message: { success: false, message: "Too many fee requests. Try again shortly." },
  });

const privateResponse = (_req, res, next) => {
  res.setHeader("Cache-Control", "private, no-store");
  next();
};

const handler = (status, action) =>
  catchAsync(async (req, res) => {
    const data = await action(req);
    return sendResponse(res, status, "Fee records", data);
  });

const receipt = (selfOnly) =>
  catchAsync(async (req, res) => {
    const document = await fees.receiptFor(req.user, req.params.id, selfOnly ? req.user.id : undefined);
    res.attachment(document.receiptNumber + ".pdf");
    res.type("application/pdf");
    await createReceipt(document, res);
  });

export const adminFeesRoutes = Router();
adminFeesRoutes.use(privateResponse, limits());
adminFeesRoutes.get(
  "/dashboard",
  validate(z.object({ academicYear: string(50).optional(), classId: uuid.optional() }).strict(), "query"),
  handler(200, (req) => feeDashboard(req.user, req.query))
);
adminFeesRoutes.get(
  "/categories",
  handler(200, (req) => fees.listCategories(req.user))
);
adminFeesRoutes.post(
  "/categories",
  validate(category),
  handler(201, (req) => fees.createCategory(req.user, req.body))
);
adminFeesRoutes.get(
  "/structures",
  validate(structuresQuery, "query"),
  handler(200, (req) => fees.listStructures(req.user, req.query))
);
adminFeesRoutes.get(
  "/structures/:id",
  validate(ids, "params"),
  handler(200, (req) => fees.getStructure(req.user, req.params.id))
);
adminFeesRoutes.get(
  "/structures/:id/students",
  validate(ids, "params"),
  validate(structureStudentsQuery, "query"),
  handler(200, (req) => fees.structureStudents(req.user, req.params.id, req.query))
);
adminFeesRoutes.post(
  "/structures",
  validate(structure),
  handler(201, (req) => fees.createStructure(req.user, req.body))
);
adminFeesRoutes.post(
  "/structures/:id/publish",
  validate(ids, "params"),
  handler(200, (req) => fees.publishStructure(req.user, req.params.id))
);
adminFeesRoutes.post(
  "/assignments/preview",
  validate(assignment),
  handler(200, (req) => fees.assignFees(req.user, req.body.structureId, req.body.studentIds, { preview: true }))
);
adminFeesRoutes.post(
  "/assignments",
  validate(assignment),
  handler(201, (req) => fees.assignFees(req.user, req.body.structureId, req.body.studentIds))
);
adminFeesRoutes.get(
  "/assignments",
  validate(index, "query"),
  handler(200, (req) => fees.listAssignments(req.user, req.query))
);
adminFeesRoutes.get(
  "/assignments/:id",
  validate(ids, "params"),
  handler(200, (req) => fees.assignmentDetailsFor(req.user, req.params.id))
);
adminFeesRoutes.post(
  "/assignments/:id/reminder",
  validate(ids, "params"),
  validate(z.object({}).strict()),
  handler(201, (req) => fees.remindFees(req.user, req.params.id))
);
adminFeesRoutes.get(
  "/students",
  validate(studentAccountsQuery, "query"),
  handler(200, (req) => fees.listFeeStudents(req.user, req.query))
);
adminFeesRoutes.get(
  "/students/:id",
  validate(ids, "params"),
  validate(z.object({ academicYear: string(50).optional() }).strict(), "query"),
  handler(200, (req) => fees.studentFeeAccount(req.user, req.params.id, req.query))
);
adminFeesRoutes.get(
  "/payments",
  validate(adminPaymentsQuery, "query"),
  handler(200, (req) => fees.listAdminPayments(req.user, req.query))
);
adminFeesRoutes.get(
  "/payments/:id",
  validate(ids, "params"),
  handler(200, (req) => fees.adminPaymentDetails(req.user, req.params.id))
);
adminFeesRoutes.post(
  "/payments",
  validate(payment),
  handler(201, (req) => fees.recordPayment(req.user, req.body))
);
adminFeesRoutes.post(
  "/payments/:id/confirm",
  validate(ids, "params"),
  validate(z.object({}).strict()),
  handler(200, (req) => fees.changePayment(req.user, req.params.id, "confirm"))
);
adminFeesRoutes.post(
  "/payments/:id/reverse",
  validate(ids, "params"),
  validate(reversal),
  handler(200, (req) => fees.changePayment(req.user, req.params.id, "reverse", req.body.reason))
);
adminFeesRoutes.post(
  "/adjustments",
  validate(adjustment),
  handler(201, (req) => fees.adjustFees(req.user, req.body))
);
adminFeesRoutes.get(
  "/outstanding",
  validate(outstandingQuery, "query"),
  handler(200, (req) => fees.listOutstandingFees(req.user, req.query))
);
adminFeesRoutes.get(
  "/receipts",
  validate(receiptsQuery, "query"),
  handler(200, (req) => fees.listAdminReceipts(req.user, req.query))
);
adminFeesRoutes.get("/receipts/:id/download", validate(ids, "params"), receipt(false));
adminFeesRoutes.get(
  "/reminders",
  validate(outstandingQuery, "query"),
  handler(200, (req) => fees.listReminders(req.user, req.query))
);
adminFeesRoutes.get(
  "/reports",
  validate(report, "query"),
  handler(200, async (req) => {
    const { rows, ...summary } = await feeCollectionReport(req.user, req.query);
    return { ...summary, paymentCount: rows.length };
  })
);
adminFeesRoutes.get(
  "/reports/download",
  validate(report, "query"),
  catchAsync(async (req, res) => {
    const data = await feeCollectionReport(req.user, req.query);
    const { format } = req.query;
    res.attachment("blumark-fee-collections." + format);
    res.type(
      format === "pdf"
        ? "application/pdf"
        : "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    );
    await exportCollections(data, format, res);
  })
);

export const studentFeesRoutes = Router();
studentFeesRoutes.use(privateResponse, limits());
studentFeesRoutes.get(
  "/overview",
  validate(mine, "query"),
  handler(200, (req) => fees.studentOverview(req.user, req.query))
);
studentFeesRoutes.get(
  "/assignments/:id",
  validate(ids, "params"),
  handler(200, (req) => fees.assignmentDetailsFor(req.user, req.params.id, req.user.id))
);
studentFeesRoutes.get(
  "/payments",
  validate(studentPaymentsQuery, "query"),
  handler(200, (req) => fees.listStudentPayments(req.user, req.query))
);
studentFeesRoutes.get(
  "/payments/:id",
  validate(ids, "params"),
  handler(200, (req) => fees.studentPaymentDetails(req.user, req.params.id))
);
studentFeesRoutes.get(
  "/receipts",
  validate(mine, "query"),
  handler(200, (req) => fees.listStudentReceipts(req.user, req.query))
);
studentFeesRoutes.get("/receipts/:id/download", validate(ids, "params"), receipt(true));
