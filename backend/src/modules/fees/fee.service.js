import { createHash, randomUUID } from "node:crypto";
import prisma from "../../config/prisma.js";
import AppError from "../../utils/AppError.js";
import { createAuditLog } from "../../utils/auditLogger.js";

const assignmentDetails = {
  enrollment: { select: {
    institution: { select: { name: true } },
    schoolClass: { select: { name: true, division: true } },
    student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } },
  } },
  installments: {
    orderBy: { position: "asc" },
    include: {
      adjustments: { orderBy: { createdAt: "asc" } },
      allocations: { include: { payment: { select: { status: true } } } },
    },
  },
  payments: {
    orderBy: [{ paidOn: "desc" }, { id: "desc" }],
    include: { reversal: { select: { createdAt: true } } },
  },
};
const components = {
  items: { include: { category: { select: { name: true, code: true } } } },
  schedule: { orderBy: { position: "asc" } },
};
const notFound = () => new AppError("Fee record not found", 404);
const conflict = message => new AppError(message, 409);
const date = value => new Date(value + "T00:00:00Z");
const today = () => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata" }).format(new Date());
const sum = (rows, key) => rows.reduce((total, row) => total + row[key], 0);

async function transaction(work, db, retryUnique = false) {
  for (let attempt = 0; ; attempt++) {
    try {
      return await db.$transaction(work, { isolationLevel: "Serializable" });
    } catch (error) {
      if (!(error.code === "P2034" || (retryUnique && error.code === "P2002")) || attempt >= 2) throw error;
    }
  }
}

const audit = (tx, user, action, entityType, entityId) => createAuditLog({
  tx, institutionId: user.institutionId, actorId: user.id, action, entityType, entityId,
});

const notify = (tx, user, recipientId, type, title, body) => tx.notification.create({
  data: { institutionId: user.institutionId, senderId: user.id, recipientId, type, title, body },
});

export function balances(assignment, asOf) {
  const installments = assignment.installments.map(({ adjustments, allocations, ...item }) => {
    const concessionsMinor = sum(adjustments.filter(row => row.kind !== "CHARGE"), "amountMinor");
    const chargesMinor = sum(adjustments.filter(row => row.kind === "CHARGE"), "amountMinor");
    const payableMinor = item.originalMinor + chargesMinor - concessionsMinor;
    const paidMinor = sum(allocations.filter(row => row.payment.status === "CONFIRMED"), "amountMinor");
    const outstandingMinor = payableMinor - paidMinor;
    return { ...item, adjustments, concessionsMinor, chargesMinor, payableMinor, paidMinor, outstandingMinor,
      overdueMinor: item.dueOn.toISOString().slice(0, 10) < asOf ? outstandingMinor : 0 };
  });
  const outstandingMinor = sum(installments, "outstandingMinor");
  const paidMinor = sum(installments, "paidMinor");
  return { installments, paidMinor, outstandingMinor, payableMinor: sum(installments, "payableMinor"),
    concessionsMinor: sum(installments, "concessionsMinor"), chargesMinor: sum(installments, "chargesMinor"),
    overdueMinor: sum(installments, "overdueMinor"),
    status: outstandingMinor === 0 ? "PAID" : paidMinor === 0 ? "UNPAID" : "PARTIALLY_PAID" };
}

function serializeAssignment(assignment) {
  const { installments: _installments, payments, snapshot, id, academicYear, currency, originalMinor } = assignment;
  const totals = balances(assignment, today());
  return { id, academicYear, currency, originalMinor, snapshot, ...totals,
    installments: totals.installments.map(({ id, label, dueOn, originalMinor, payableMinor, paidMinor, outstandingMinor, overdueMinor }) =>
      ({ id, label, dueOn, originalMinor, payableMinor, paidMinor, outstandingMinor, overdueMinor })),
    payments: payments.map(({ id, status, amountMinor, paidOn, method, receiptNumber }) =>
      ({ id, status, amountMinor, paidOn, method, receiptNumber })),
  };
}

export const listCategories = ({ institutionId }) => prisma.feeCategory.findMany({
  where: { institutionId }, orderBy: { name: "asc" }, take: 200,
});

export const createCategory = (user, data) => transaction(async tx => {
  const row = await tx.feeCategory.create({ data: { ...data, institutionId: user.institutionId } });
  await audit(tx, user, "FEE_CATEGORY_CREATED", "FeeCategory", row.id);
  return row;
}, prisma);

export const listStructures = ({ institutionId }) => prisma.feeStructure.findMany({
  where: { institutionId }, include: components, orderBy: { createdAt: "desc" }, take: 100,
});

export const createStructure = (user, { items, schedule, effectiveOn, ...input }) => transaction(async tx => {
  const { institutionId, id: createdBy } = user;
  const schoolClass = await tx.schoolClass.findFirst({
    where: { id: input.classId, institutionId, isActive: true }, select: { academicYear: true },
  });
  if (!schoolClass) throw notFound();
  const categoryIds = [...new Set(items.map(item => item.categoryId))];
  if (await tx.feeCategory.count({ where: { institutionId, active: true, id: { in: categoryIds } } }) !== categoryIds.length) {
    throw notFound();
  }
  const total = sum(items, "amountMinor");
  if (total > 2_147_483_647 || total !== sum(schedule, "amountMinor") ||
      schedule.some((entry, index) => entry.dueOn < effectiveOn || (index > 0 && entry.dueOn < schedule[index - 1].dueOn))) {
    throw new AppError("Installments must match the structure total and have ordered due dates on or after the effective date", 422);
  }
  const row = await tx.feeStructure.create({ data: {
    ...input, institutionId, createdBy, academicYear: schoolClass.academicYear,
    effectiveOn: date(effectiveOn),
  } });
  await tx.feeStructureItem.createMany({
    data: items.map(item => ({ ...item, structureId: row.id, institutionId })),
  });
  await tx.feeScheduleEntry.createMany({
    data: schedule.map((entry, index) => ({ ...entry, dueOn: date(entry.dueOn), position: index + 1, structureId: row.id, institutionId })),
  });
  await audit(tx, user, "FEE_STRUCTURE_CREATED", "FeeStructure", row.id);
  return row;
}, prisma);

export const publishStructure = (user, id) => transaction(async tx => {
  const result = await tx.feeStructure.updateMany({
    where: { id, institutionId: user.institutionId, status: "DRAFT" }, data: { status: "PUBLISHED" },
  });
  if (!result.count) throw notFound();
  await audit(tx, user, "FEE_STRUCTURE_PUBLISHED", "FeeStructure", id);
  return { id, status: "PUBLISHED" };
}, prisma);

export const assignFees = (user, structureId, studentIds, { preview = false } = {}) => transaction(async tx => {
  const { institutionId, id: assignedBy } = user;
  const structure = await tx.feeStructure.findFirst({
    where: { id: structureId, institutionId, status: "PUBLISHED" }, include: components,
  });
  if (!structure) throw notFound();
  const { classId, currency, academicYear, schedule, items } = structure;
  const students = await tx.enrollment.findMany({
    where: { institutionId, classId, isActive: true, studentId: { in: studentIds }, student: { role: "STUDENT", isActive: true } },
    select: { studentId: true },
  });
  if (students.length !== studentIds.length) throw notFound();
  const existing = await tx.feeAssignment.findMany({
    where: { institutionId, structureId, studentId: { in: studentIds } }, select: { studentId: true },
  });
  const seen = new Set(existing.map(row => row.studentId));
  const originalMinor = sum(schedule, "amountMinor");
  const eligible = students.filter(({ studentId }) => !seen.has(studentId));
  if (preview) return {
    eligible: eligible.length, alreadyAssigned: seen.size,
    amountPerStudentMinor: originalMinor, totalMinor: originalMinor * eligible.length,
  };
  if (!eligible.length) return { assigned: 0, alreadyAssigned: seen.size };

  const snapshot = { name: structure.name, items: items.map(({ category, label, amountMinor, mandatory }) =>
    ({ category: category.name, label, amountMinor, mandatory })) };
  const entries = eligible.map(({ studentId }) => ({
    id: randomUUID(), institutionId, assignedBy, structureId, classId, studentId,
    academicYear, currency, originalMinor, snapshot,
  }));
  await tx.feeAssignment.createMany({ data: entries });
  await tx.feeInstallment.createMany({ data: entries.flatMap(entry =>
    schedule.map(({ position, label, dueOn, amountMinor }) =>
      ({ assignmentId: entry.id, institutionId, position, label, dueOn, originalMinor: amountMinor }))) });
  await tx.auditLog.createMany({ data: entries.map(entry => ({
    institutionId, actorId: assignedBy, action: "FEES_ASSIGNED", entityType: "FeeAssignment", entityId: entry.id,
  })) });
  await tx.notification.createMany({ data: entries.map(({ studentId }) => ({
    institutionId, senderId: assignedBy, recipientId: studentId, type: "FEE_ASSIGNED",
    title: "New fee assignment", body: "Open My Fees to review your fees and due dates.",
  })) });
  return { assigned: entries.length, alreadyAssigned: seen.size };
}, prisma, true);

export async function listAssignments(user, { studentId, academicYear, page }) {
  const rows = await prisma.feeAssignment.findMany({
    where: { institutionId: user.institutionId, ...(studentId && { studentId }), ...(academicYear && { academicYear }) },
    orderBy: [{ assignedAt: "desc" }, { id: "desc" }], skip: (page - 1) * 20, take: 21,
    select: { id: true, studentId: true, academicYear: true, currency: true, originalMinor: true, snapshot: true, assignedAt: true,
      enrollment: { select: { student: { select: { fullName: true } } } } },
  });
  return { page, hasMore: rows.length > 20, assignments: rows.slice(0, 20).map(({ enrollment, ...row }) => ({ ...row, studentName: enrollment.student.fullName })) };
}

async function loadAssignment(db, institutionId, id, studentId) {
  const assignment = await db.feeAssignment.findFirst({
    where: { id, institutionId, ...(studentId && { studentId }) }, include: assignmentDetails,
  });
  if (!assignment) throw notFound();
  return assignment;
}

export const assignmentDetailsFor = (user, id, studentId) =>
  prisma.$transaction(async tx => serializeAssignment(await loadAssignment(tx, user.institutionId, id, studentId)), { isolationLevel: "RepeatableRead" });

function verifyAllocation(assignment, items) {
  const installments = new Map(balances(assignment, today()).installments.map(item => [item.id, item]));
  for (const item of items) {
    const installment = installments.get(item.installmentId);
    if (!installment || item.amountMinor > installment.outstandingMinor) {
      throw conflict("Payment exceeds the outstanding installment balance or the installment is unavailable");
    }
  }
}

function receiptNumber(id) {
  return "BM-" + id.toUpperCase();
}

async function receiptSnapshot(tx, assignment, allocations, amountMinor, recordedBy) {
  const { institution, schoolClass, student } = assignment.enrollment;
  const recorder = await tx.profile.findFirst({
    where: { id: recordedBy, institutionId: assignment.institutionId },
    select: { fullName: true },
  });
  return { currency: assignment.currency, fee: assignment.snapshot.name,
    academicYear: assignment.academicYear,
    institutionName: institution.name,
    className: [schoolClass.name, schoolClass.division].filter(Boolean).join(" "),
    studentName: student.fullName,
    studentNumber: student.studentDetails?.studentNumber ?? null,
    recorder: recorder?.fullName ?? null,
    issuedAt: new Date().toISOString(),
    outstandingMinor: balances(assignment, today()).outstandingMinor - amountMinor,
    allocations: allocations.map(({ installmentId, amountMinor: allocatedMinor }) => ({
      label: assignment.installments.find(item => item.id === installmentId).label, amountMinor: allocatedMinor,
    })),
  };
}

export const recordPayment = (user, input) => transaction(async tx => {
  const { institutionId, id: recordedBy } = user;
  const { idempotencyKey, assignmentId, amountMinor, paidOn, method, allocations, reference, remarks } = input;
  const requestDigest = createHash("sha256").update(JSON.stringify(input)).digest("hex");
  const prior = await tx.feePayment.findUnique({ where: { institutionId_idempotencyKey: { institutionId, idempotencyKey } } });
  if (prior) {
    if (prior.requestDigest !== requestDigest) throw conflict("This payment reference was already used for another request");
    return prior;
  }
  if (paidOn > today() || sum(allocations, "amountMinor") !== amountMinor) {
    throw new AppError("Use a current or past payment date and allocation amounts that match the payment", 422);
  }
  if (reference && await tx.feePayment.findFirst({
    where: { institutionId, method, reference, status: { not: "REVERSED" } },
    select: { id: true },
  })) throw conflict("This transaction reference was already recorded");
  const assignment = await loadAssignment(tx, institutionId, assignmentId);
  verifyAllocation(assignment, allocations);
  const status = method === "CHEQUE" ? "PENDING_CLEARANCE" : "CONFIRMED";
  const row = await tx.feePayment.create({ data: {
    institutionId, assignmentId, recordedBy, idempotencyKey, requestDigest, amountMinor, paidOn: date(paidOn),
    method, reference, remarks, status,
  } });
  await tx.feePaymentAllocation.createMany({
    data: allocations.map(item => ({ ...item, institutionId, assignmentId, paymentId: row.id })),
  });
  const posted = status === "CONFIRMED"
    ? await tx.feePayment.update({ where: { id: row.id }, data: { receiptNumber: receiptNumber(row.id), receiptSnapshot: await receiptSnapshot(tx, assignment, allocations, amountMinor, recordedBy) } })
    : row;
  await audit(tx, user, "FEE_PAYMENT_RECORDED", "FeePayment", row.id);
  await notify(tx, user, assignment.studentId, "FEE_PAYMENT_RECORDED", "Fee payment recorded",
    status === "CONFIRMED" ? "Your institution recorded a fee payment." : "Your cheque payment is awaiting clearance.");
  return posted;
}, prisma, true);

export const changePayment = (user, id, transition, reason) => transaction(async tx => {
  const { institutionId } = user;
  const payment = await tx.feePayment.findFirst({ where: { id, institutionId }, include: { allocations: true } });
  if (!payment) throw notFound();
  const assignment = await loadAssignment(tx, institutionId, payment.assignmentId);
  let data;
  if (transition === "confirm") {
    if (payment.status !== "PENDING_CLEARANCE") throw conflict("Only a pending cheque payment can be confirmed");
    verifyAllocation(assignment, payment.allocations);
    data = { status: "CONFIRMED", receiptNumber: receiptNumber(id),
      receiptSnapshot: await receiptSnapshot(tx, assignment, payment.allocations, payment.amountMinor, payment.recordedBy) };
  } else {
    if (payment.status === "REVERSED") throw conflict("Payment already reversed");
    await tx.feePaymentReversal.create({ data: { paymentId: id, institutionId, reversedBy: user.id, reason } });
    data = { status: "REVERSED" };
  }
  const updated = await tx.feePayment.update({ where: { id }, data });
  await audit(tx, user, "FEE_PAYMENT_" + data.status, "FeePayment", id);
  await notify(tx, user, assignment.studentId, "FEE_PAYMENT_" + data.status,
    "Fee payment " + data.status.toLowerCase(), "Open My Fees to review your updated payment history.");
  return updated;
}, prisma);

export const adjustFees = (user, { assignmentId, installmentId, kind, amountMinor, reason }) => transaction(async tx => {
  const { institutionId } = user;
  const assignment = await loadAssignment(tx, institutionId, assignmentId);
  const installment = balances(assignment, today()).installments.find(item => item.id === installmentId);
  if (!installment) throw notFound();
  if (kind !== "CHARGE" && amountMinor > installment.outstandingMinor) throw conflict("Concession exceeds the outstanding amount");
  if (kind === "CHARGE" && installment.payableMinor + amountMinor > 2_147_483_647) throw conflict("Charge exceeds the maximum installment balance");
  const row = await tx.feeAdjustment.create({
    data: { institutionId, installmentId, kind, amountMinor, reason, approvedBy: user.id },
  });
  await audit(tx, user, "FEE_ADJUSTMENT_APPROVED", "FeeAdjustment", row.id);
  await notify(tx, user, assignment.studentId, "FEE_ADJUSTMENT_APPROVED", "Fee adjustment applied", "Open My Fees to review your updated balance.");
  return row;
}, prisma);

export async function receiptFor(user, id, studentId) {
  const receipt = await prisma.feePayment.findFirst({
    where: { id, institutionId: user.institutionId, receiptNumber: { not: null },
      ...(studentId && { assignment: { studentId, institutionId: user.institutionId } }),
    },
    select: { receiptNumber: true, receiptSnapshot: true, status: true,
      paidOn: true, amountMinor: true, method: true, reference: true },
  });
  if (!receipt?.receiptSnapshot) throw notFound();
  await audit(prisma, user, "FEE_RECEIPT_GENERATED", "FeePayment", id);
  return receipt;
}

export const remindFees = (user, id) => transaction(async tx => {
  const { institutionId } = user;
  const assignment = await loadAssignment(tx, institutionId, id);
  if (balances(assignment, today()).outstandingMinor <= 0) throw conflict("This fee assignment has no outstanding balance");
  const prior = await tx.notification.findFirst({ where: {
    institutionId, recipientId: assignment.studentId, type: "FEE_BALANCE_REMINDER",
    createdAt: { gte: new Date(Date.now() - 86_400_000) },
  }, select: { id: true } });
  if (prior) throw conflict("This student already received a fee reminder in the last 24 hours");
  await notify(tx, user, assignment.studentId, "FEE_BALANCE_REMINDER", "Outstanding fees",
    "Please review your outstanding balance and due dates in My Fees.");
  await audit(tx, user, "FEE_REMINDER_SENT", "FeeAssignment", id);
  return { sent: true };
}, prisma);
