import { createHash, randomUUID } from "node:crypto";
import { Prisma } from "@prisma/client";
import prisma from "../../config/prisma.js";
import AppError from "../../utils/AppError.js";
import { createAuditLog } from "../../utils/auditLogger.js";
import { isEmailConfigured, sendFeeReminderEmail } from "../../config/email.js";

const assignmentDetails = {
  enrollment: {
    select: {
      institution: { select: { name: true } },
      schoolClass: { select: { id: true, name: true, division: true } },
      student: {
        select: {
          id: true,
          fullName: true,
          email: true,
          studentDetails: { select: { studentNumber: true } },
        },
      },
    },
  },
  installments: {
    orderBy: { position: "asc" },
    include: {
      adjustments: {
        orderBy: { createdAt: "asc" },
        include: { approver: { select: { fullName: true } } },
      },
      allocations: { include: { payment: { select: { status: true } } } },
    },
  },
  payments: {
    orderBy: [{ paidOn: "desc" }, { createdAt: "desc" }, { id: "desc" }],
    include: {
      recorder: { select: { fullName: true } },
      reversal: {
        select: {
          createdAt: true,
          reason: true,
          approver: { select: { fullName: true } },
        },
      },
      allocations: { select: { installmentId: true, amountMinor: true } },
    },
  },
};
const components = {
  items: { include: { category: { select: { name: true, code: true } } } },
  schedule: { orderBy: { position: "asc" } },
};
const notFound = () => new AppError("Fee record not found", 404);
const conflict = (message) => new AppError(message, 409);
const date = (value) => new Date(value + "T00:00:00Z");
const today = () => new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata" }).format(new Date());
const sum = (rows, key) => rows.reduce((total, row) => total + row[key], 0);
const toNum = (value) => Number(value ?? 0);
const classLabel = (schoolClass) =>
  [schoolClass?.name, schoolClass?.division].filter(Boolean).join(" ");

async function transaction(work, db, retryUnique = false) {
  for (let attempt = 0; ; attempt++) {
    try {
      return await db.$transaction(work, { isolationLevel: "Serializable" });
    } catch (error) {
      if (!(error.code === "P2034" || (retryUnique && error.code === "P2002")) || attempt >= 2) throw error;
    }
  }
}

const audit = (tx, user, action, entityType, entityId) =>
  createAuditLog({
    tx,
    institutionId: user.institutionId,
    actorId: user.id,
    action,
    entityType,
    entityId,
  });

const notify = (tx, user, recipientId, type, title, body) =>
  tx.notification.create({
    data: { institutionId: user.institutionId, senderId: user.id, recipientId, type, title, body },
  });

export function balances(assignment, asOf) {
  const installments = assignment.installments.map(({ adjustments, allocations, ...item }) => {
    const concessionsMinor = sum(adjustments.filter((row) => row.kind !== "CHARGE"), "amountMinor");
    const chargesMinor = sum(adjustments.filter((row) => row.kind === "CHARGE"), "amountMinor");
    const payableMinor = item.originalMinor + chargesMinor - concessionsMinor;
    const paidMinor = sum(allocations.filter((row) => row.payment.status === "CONFIRMED"), "amountMinor");
    const outstandingMinor = payableMinor - paidMinor;
    return {
      ...item,
      adjustments,
      concessionsMinor,
      chargesMinor,
      payableMinor,
      paidMinor,
      outstandingMinor,
      overdueMinor: item.dueOn.toISOString().slice(0, 10) < asOf ? outstandingMinor : 0,
    };
  });
  const outstandingMinor = sum(installments, "outstandingMinor");
  const paidMinor = sum(installments, "paidMinor");
  return {
    installments,
    paidMinor,
    outstandingMinor,
    payableMinor: sum(installments, "payableMinor"),
    concessionsMinor: sum(installments, "concessionsMinor"),
    chargesMinor: sum(installments, "chargesMinor"),
    overdueMinor: sum(installments, "overdueMinor"),
    status: outstandingMinor === 0 ? "PAID" : paidMinor === 0 ? "UNPAID" : "PARTIALLY_PAID",
  };
}

function installmentStatus(item) {
  if (item.outstandingMinor === 0) return "PAID";
  if (item.overdueMinor > 0) return "OVERDUE";
  if (item.paidMinor > 0) return "PARTIALLY_PAID";
  return "UPCOMING";
}

function serializeAssignment(assignment, { includeInternalAudit = false } = {}) {
  const {
    installments: _installments,
    payments,
    snapshot,
    id,
    structureId,
    classId,
    studentId,
    academicYear,
    currency,
    originalMinor,
    assignedAt,
    enrollment,
  } = assignment;
  const totals = balances(assignment, today());
  const installmentLabels = new Map(totals.installments.map((inst) => [inst.id, inst.label]));
  const schoolClass = enrollment?.schoolClass;
  const student = enrollment?.student;

  return {
    id,
    structureId,
    classId,
    className: classLabel(schoolClass),
    studentId,
    studentName: student?.fullName ?? null,
    studentNumber: student?.studentDetails?.studentNumber ?? null,
    institutionName: enrollment?.institution?.name ?? null,
    assignedAt,
    academicYear,
    currency,
    originalMinor,
    snapshot,
    ...totals,
    installments: totals.installments.map(
      ({
        id: instId,
        position,
        label,
        dueOn,
        originalMinor: instOriginal,
        concessionsMinor,
        chargesMinor,
        payableMinor,
        paidMinor,
        outstandingMinor,
        overdueMinor,
        adjustments,
      }) => ({
        id: instId,
        position,
        label,
        dueOn,
        originalMinor: instOriginal,
        concessionsMinor,
        chargesMinor,
        payableMinor,
        paidMinor,
        outstandingMinor,
        overdueMinor,
        status: installmentStatus({ outstandingMinor, overdueMinor, paidMinor }),
        adjustments: (adjustments ?? []).map((adj) => ({
          id: adj.id,
          kind: adj.kind,
          amountMinor: adj.amountMinor,
          reason: adj.reason,
          createdAt: adj.createdAt,
          ...(includeInternalAudit && { approverName: adj.approver?.fullName ?? null }),
        })),
      })
    ),
    payments: payments.map(
      ({
        id: paymentId,
        status,
        amountMinor,
        paidOn,
        method,
        reference,
        remarks,
        receiptNumber,
        createdAt,
        reversal,
        recorder,
        allocations,
      }) => ({
        id: paymentId,
        status,
        amountMinor,
        paidOn,
        method,
        reference,
        remarks,
        receiptNumber,
        createdAt,
        reversedAt: reversal?.createdAt ?? null,
        allocations: (allocations ?? []).map((al) => ({
          installmentId: al.installmentId,
          label: installmentLabels.get(al.installmentId) ?? "Installment",
          amountMinor: al.amountMinor,
        })),
        ...(includeInternalAudit && {
          recorderName: recorder?.fullName ?? null,
          reversalReason: reversal?.reason ?? null,
          reversedByName: reversal?.approver?.fullName ?? null,
        }),
      })
    ),
  };
}

export const listCategories = async ({ institutionId }) => {
  const rows = await prisma.feeCategory.findMany({
    where: { institutionId },
    include: { _count: { select: { items: true } } },
    orderBy: { name: "asc" },
    take: 200,
  });
  return rows.map(({ _count, ...row }) => ({
    ...row,
    usageCount: _count.items,
  }));
};

export const createCategory = (user, data) =>
  transaction(async (tx) => {
    const row = await tx.feeCategory.create({ data: { ...data, institutionId: user.institutionId } });
    await audit(tx, user, "FEE_CATEGORY_CREATED", "FeeCategory", row.id);
    return row;
  }, prisma);

export const listStructures = async ({ institutionId }, { search, classId, academicYear, status } = {}) => {
  const rows = await prisma.feeStructure.findMany({
    where: {
      institutionId,
      ...(classId && { classId }),
      ...(academicYear && { academicYear }),
      ...(status && { status }),
      ...(search && {
        OR: [
          { name: { contains: search, mode: "insensitive" } },
          { description: { contains: search, mode: "insensitive" } },
          { schoolClass: { name: { contains: search, mode: "insensitive" } } },
        ],
      }),
    },
    include: {
      ...components,
      schoolClass: { select: { id: true, name: true, division: true, academicYear: true } },
      creator: { select: { fullName: true } },
      _count: { select: { assignments: true } },
    },
    orderBy: { createdAt: "desc" },
    take: 100,
  });
  return rows.map(({ _count, creator, schoolClass, ...row }) => ({
    ...row,
    schoolClass,
    className: classLabel(schoolClass),
    creatorName: creator?.fullName ?? null,
    assignmentCount: _count.assignments,
    totalMinor: sum(row.items, "amountMinor"),
  }));
};

export const getStructure = async ({ institutionId }, id) => {
  const row = await prisma.feeStructure.findFirst({
    where: { id, institutionId },
    include: {
      ...components,
      schoolClass: { select: { id: true, name: true, division: true, academicYear: true } },
      creator: { select: { fullName: true } },
      _count: { select: { assignments: true } },
    },
  });
  if (!row) throw notFound();
  const { _count, creator, schoolClass, ...rest } = row;
  return {
    ...rest,
    schoolClass,
    className: classLabel(schoolClass),
    creatorName: creator?.fullName ?? null,
    assignmentCount: _count.assignments,
    totalMinor: sum(row.items, "amountMinor"),
  };
};

export async function structureStudents({ institutionId }, structureId, { search = "", page = 1, limit = 25 } = {}) {
  const structure = await prisma.feeStructure.findFirst({
    where: { id: structureId, institutionId },
    select: { id: true, classId: true, academicYear: true, name: true, status: true },
  });
  if (!structure) throw notFound();

  const searchFilter = search.trim()
    ? Prisma.sql`AND (
        p.full_name ILIKE ${"%" + search.trim() + "%"}
        OR COALESCE(sd.student_number, '') ILIKE ${"%" + search.trim() + "%"}
        OR p.email ILIKE ${"%" + search.trim() + "%"}
      )`
    : Prisma.empty;
  const offset = (page - 1) * limit;

  const [rows, [counts]] = await Promise.all([
    prisma.$queryRaw`
      SELECT p.id AS "studentId", p.full_name AS "fullName", p.email,
        sd.student_number AS "studentNumber", e.enrolled_at AS "enrolledAt",
        EXISTS (
          SELECT 1 FROM fee_assignments fa
          WHERE fa.institution_id = ${institutionId}::uuid
            AND fa.structure_id = ${structureId}::uuid
            AND fa.student_id = p.id
        ) AS "alreadyAssigned",
        COUNT(*) OVER()::int AS "totalCount"
      FROM enrollments e
      JOIN profiles p ON p.id = e.student_id AND p.institution_id = e.institution_id
      LEFT JOIN student_details sd ON sd.profile_id = p.id AND sd.institution_id = p.institution_id
      WHERE e.institution_id = ${institutionId}::uuid
        AND e.class_id = ${structure.classId}::uuid
        AND e.is_active = true
        AND p.role = 'STUDENT'
        AND p.is_active = true
        ${searchFilter}
      ORDER BY "alreadyAssigned" ASC, p.full_name ASC, p.id ASC
      LIMIT ${limit} OFFSET ${offset}
    `,
    prisma.$queryRaw`
      SELECT COUNT(*)::int AS "totalEligibleInClass",
        COUNT(*) FILTER (WHERE EXISTS (
          SELECT 1 FROM fee_assignments fa
          WHERE fa.institution_id = ${institutionId}::uuid
            AND fa.structure_id = ${structureId}::uuid
            AND fa.student_id = e.student_id
        ))::int AS "alreadyAssignedCount"
      FROM enrollments e
      JOIN profiles p ON p.id = e.student_id AND p.institution_id = e.institution_id
      WHERE e.institution_id = ${institutionId}::uuid
        AND e.class_id = ${structure.classId}::uuid
        AND e.is_active = true
        AND p.role = 'STUDENT'
        AND p.is_active = true
    `,
  ]);

  const total = rows[0]?.totalCount ?? 0;
  return {
    structureId: structure.id,
    classId: structure.classId,
    page,
    limit,
    total,
    hasMore: offset + rows.length < total,
    totalEligibleInClass: counts?.totalEligibleInClass ?? 0,
    alreadyAssignedCount: counts?.alreadyAssignedCount ?? 0,
    students: rows.map(({ totalCount: _t, ...item }) => item),
  };
}

export const createStructure = (user, { items, schedule, effectiveOn, ...input }) =>
  transaction(async (tx) => {
    const { institutionId, id: createdBy } = user;
    const schoolClass = await tx.schoolClass.findFirst({
      where: { id: input.classId, institutionId, isActive: true },
      select: { academicYear: true },
    });
    if (!schoolClass) throw notFound();
    const categoryIds = [...new Set(items.map((item) => item.categoryId))];
    if (
      (await tx.feeCategory.count({
        where: { institutionId, active: true, id: { in: categoryIds } },
      })) !== categoryIds.length
    ) {
      throw notFound();
    }
    const total = sum(items, "amountMinor");
    if (
      total > 2_147_483_647 ||
      total !== sum(schedule, "amountMinor") ||
      schedule.some(
        (entry, index) => entry.dueOn < effectiveOn || (index > 0 && entry.dueOn < schedule[index - 1].dueOn)
      )
    ) {
      throw new AppError(
        "Installments must match the structure total and have ordered due dates on or after the effective date",
        422
      );
    }
    const row = await tx.feeStructure.create({
      data: {
        ...input,
        institutionId,
        createdBy,
        academicYear: schoolClass.academicYear,
        effectiveOn: date(effectiveOn),
      },
    });
    await tx.feeStructureItem.createMany({
      data: items.map((item) => ({ ...item, structureId: row.id, institutionId })),
    });
    await tx.feeScheduleEntry.createMany({
      data: schedule.map((entry, index) => ({
        ...entry,
        dueOn: date(entry.dueOn),
        position: index + 1,
        structureId: row.id,
        institutionId,
      })),
    });
    await audit(tx, user, "FEE_STRUCTURE_CREATED", "FeeStructure", row.id);
    return row;
  }, prisma);

export const publishStructure = (user, id) =>
  transaction(async (tx) => {
    const result = await tx.feeStructure.updateMany({
      where: { id, institutionId: user.institutionId, status: "DRAFT" },
      data: { status: "PUBLISHED" },
    });
    if (!result.count) throw notFound();
    await audit(tx, user, "FEE_STRUCTURE_PUBLISHED", "FeeStructure", id);
    return { id, status: "PUBLISHED" };
  }, prisma);

export const assignFees = (user, structureId, studentIds, { preview = false } = {}) =>
  transaction(
    async (tx) => {
      const { institutionId, id: assignedBy } = user;
      const structure = await tx.feeStructure.findFirst({
        where: { id: structureId, institutionId, status: "PUBLISHED" },
        include: components,
      });
      if (!structure) throw notFound();
      const { classId, currency, academicYear, schedule, items } = structure;
      const students = await tx.enrollment.findMany({
        where: {
          institutionId,
          classId,
          isActive: true,
          studentId: { in: studentIds },
          student: { role: "STUDENT", isActive: true },
        },
        select: { studentId: true },
      });
      if (students.length !== studentIds.length) throw notFound();
      const existing = await tx.feeAssignment.findMany({
        where: { institutionId, structureId, studentId: { in: studentIds } },
        select: { studentId: true },
      });
      const seen = new Set(existing.map((row) => row.studentId));
      const originalMinor = sum(schedule, "amountMinor");
      const eligible = students.filter(({ studentId }) => !seen.has(studentId));
      if (preview)
        return {
          eligible: eligible.length,
          alreadyAssigned: seen.size,
          amountPerStudentMinor: originalMinor,
          totalMinor: originalMinor * eligible.length,
        };
      if (!eligible.length) return { assigned: 0, alreadyAssigned: seen.size };

      const snapshot = {
        name: structure.name,
        items: items.map(({ category, label, amountMinor, mandatory }) => ({
          category: category.name,
          label,
          amountMinor,
          mandatory,
        })),
      };
      const entries = eligible.map(({ studentId }) => ({
        id: randomUUID(),
        institutionId,
        assignedBy,
        structureId,
        classId,
        studentId,
        academicYear,
        currency,
        originalMinor,
        snapshot,
      }));
      await tx.feeAssignment.createMany({ data: entries });
      await tx.feeInstallment.createMany({
        data: entries.flatMap((entry) =>
          schedule.map(({ position, label, dueOn, amountMinor }) => ({
            assignmentId: entry.id,
            institutionId,
            position,
            label,
            dueOn,
            originalMinor: amountMinor,
          }))
        ),
      });
      await tx.auditLog.createMany({
        data: entries.map((entry) => ({
          institutionId,
          actorId: assignedBy,
          action: "FEES_ASSIGNED",
          entityType: "FeeAssignment",
          entityId: entry.id,
        })),
      });
      await tx.notification.createMany({
        data: entries.map(({ studentId }) => ({
          institutionId,
          senderId: assignedBy,
          recipientId: studentId,
          type: "FEE_ASSIGNED",
          title: "New fee assignment",
          body: "Open My Fees to review your fees and due dates.",
        })),
      });
      return { assigned: entries.length, alreadyAssigned: seen.size };
    },
    prisma,
    true
  );

export async function studentOverview(user, { academicYear, page = 1 } = {}) {
  const institutionId = user.institutionId;
  const studentId = user.id;
  const asOf = today();

  const [yearRows, assignments] = await Promise.all([
    prisma.feeAssignment.findMany({
      where: { institutionId, studentId },
      distinct: ["academicYear"],
      select: { academicYear: true },
      orderBy: { academicYear: "desc" },
    }),
    prisma.feeAssignment.findMany({
      where: { institutionId, studentId, ...(academicYear && { academicYear }) },
      orderBy: [{ assignedAt: "desc" }, { id: "desc" }],
      include: {
        enrollment: {
          select: {
            schoolClass: { select: { id: true, name: true, division: true } },
            student: { select: { fullName: true } },
          },
        },
        installments: {
          orderBy: { position: "asc" },
          include: {
            adjustments: { orderBy: { createdAt: "asc" } },
            allocations: { include: { payment: { select: { status: true } } } },
          },
        },
      },
    }),
  ]);

  const enriched = [];
  const allPendingInstallments = [];
  let originalMinor = 0;
  let concessionsMinor = 0;
  let chargesMinor = 0;
  let payableMinor = 0;
  let paidMinor = 0;
  let outstandingMinor = 0;
  let overdueMinor = 0;

  for (const row of assignments) {
    const totals = balances(row, asOf);
    originalMinor += row.originalMinor;
    concessionsMinor += totals.concessionsMinor;
    chargesMinor += totals.chargesMinor;
    payableMinor += totals.payableMinor;
    paidMinor += totals.paidMinor;
    outstandingMinor += totals.outstandingMinor;
    overdueMinor += totals.overdueMinor;

    const assignmentName = row.snapshot?.name ?? "Assigned fees";
    const unpaid = totals.installments.filter((inst) => inst.outstandingMinor > 0);
    for (const inst of unpaid) {
      allPendingInstallments.push({
        id: inst.id,
        assignmentId: row.id,
        assignmentName,
        academicYear: row.academicYear,
        currency: row.currency,
        position: inst.position,
        label: inst.label,
        dueOn: inst.dueOn,
        payableMinor: inst.payableMinor,
        paidMinor: inst.paidMinor,
        outstandingMinor: inst.outstandingMinor,
        overdueMinor: inst.overdueMinor,
        status: installmentStatus(inst),
      });
    }

    enriched.push({
      id: row.id,
      studentId: row.studentId,
      classId: row.classId,
      className: classLabel(row.enrollment?.schoolClass),
      academicYear: row.academicYear,
      currency: row.currency,
      originalMinor: row.originalMinor,
      concessionsMinor: totals.concessionsMinor,
      chargesMinor: totals.chargesMinor,
      payableMinor: totals.payableMinor,
      paidMinor: totals.paidMinor,
      outstandingMinor: totals.outstandingMinor,
      overdueMinor: totals.overdueMinor,
      status: totals.status,
      nextDueOn: unpaid[0]?.dueOn ?? null,
      installmentCount: totals.installments.length,
      paidInstallmentCount: totals.installments.length - unpaid.length,
      snapshot: row.snapshot,
      assignedAt: row.assignedAt,
      studentName: row.enrollment?.student?.fullName ?? null,
    });
  }

  allPendingInstallments.sort((a, b) => {
    const aOverdue = a.overdueMinor > 0 ? 0 : 1;
    const bOverdue = b.overdueMinor > 0 ? 0 : 1;
    if (aOverdue !== bOverdue) return aOverdue - bOverdue;
    const dueCmp = a.dueOn.getTime() - b.dueOn.getTime();
    if (dueCmp !== 0) return dueCmp;
    return a.position - b.position;
  });

  const overdueInstallments = allPendingInstallments.filter((inst) => inst.overdueMinor > 0);
  const completionPercent =
    payableMinor === 0
      ? enriched.length > 0
        ? 100
        : 0
      : Math.min(100, Math.max(0, Math.round((paidMinor * 100) / payableMinor)));
  const summaryStatus =
    enriched.length === 0
      ? "NO_FEES"
      : outstandingMinor === 0
        ? "PAID"
        : paidMinor === 0
          ? "UNPAID"
          : "PARTIALLY_PAID";

  const limit = 20;
  const start = (page - 1) * limit;
  const pagedAssignments = enriched.slice(start, start + limit);

  return {
    page,
    total: enriched.length,
    hasMore: start + pagedAssignments.length < enriched.length,
    availableAcademicYears: yearRows.map((r) => r.academicYear),
    summary: {
      currency: enriched[0]?.currency ?? "INR",
      academicYear: academicYear ?? null,
      assignmentCount: enriched.length,
      originalMinor,
      concessionsMinor,
      chargesMinor,
      payableMinor,
      paidMinor,
      outstandingMinor,
      overdueMinor,
      completionPercent,
      status: summaryStatus,
      nextInstallment: allPendingInstallments[0] ?? null,
      earliestOverdueInstallment: overdueInstallments[0] ?? null,
    },
    assignments: pagedAssignments,
  };
}

export async function listStudentPayments(user, { academicYear, status, page = 1 } = {}) {
  const limit = 20;
  const where = {
    institutionId: user.institutionId,
    ...(status && { status }),
    assignment: {
      institutionId: user.institutionId,
      studentId: user.id,
      ...(academicYear && { academicYear }),
    },
  };
  const [total, rows] = await Promise.all([
    prisma.feePayment.count({ where }),
    prisma.feePayment.findMany({
      where,
      orderBy: [{ paidOn: "desc" }, { createdAt: "desc" }, { id: "desc" }],
      skip: (page - 1) * limit,
      take: limit,
      include: {
        assignment: { select: { id: true, academicYear: true, currency: true, snapshot: true } },
        reversal: { select: { createdAt: true } },
        allocations: {
          include: { installment: { select: { id: true, label: true, dueOn: true } } },
        },
      },
    }),
  ]);
  return {
    page,
    total,
    hasMore: (page - 1) * limit + rows.length < total,
    payments: rows.map((row) => ({
      id: row.id,
      assignmentId: row.assignmentId,
      structureName: row.assignment?.snapshot?.name ?? "Assigned fees",
      academicYear: row.assignment?.academicYear ?? null,
      currency: row.assignment?.currency ?? "INR",
      status: row.status,
      amountMinor: row.amountMinor,
      paidOn: row.paidOn,
      method: row.method,
      reference: row.reference,
      remarks: row.remarks,
      receiptNumber: row.receiptNumber,
      createdAt: row.createdAt,
      reversedAt: row.reversal?.createdAt ?? null,
      allocations: row.allocations.map((al) => ({
        installmentId: al.installmentId,
        label: al.installment?.label ?? "Installment",
        dueOn: al.installment?.dueOn ?? null,
        amountMinor: al.amountMinor,
      })),
    })),
  };
}

export async function studentPaymentDetails(user, id) {
  const row = await prisma.feePayment.findFirst({
    where: {
      id,
      institutionId: user.institutionId,
      assignment: { institutionId: user.institutionId, studentId: user.id },
    },
    include: {
      assignment: {
        select: {
          id: true,
          academicYear: true,
          currency: true,
          snapshot: true,
          enrollment: {
            select: {
              institution: { select: { name: true } },
              schoolClass: { select: { name: true, division: true } },
            },
          },
        },
      },
      reversal: { select: { createdAt: true } },
      allocations: {
        include: { installment: { select: { id: true, label: true, dueOn: true, position: true } } },
      },
    },
  });
  if (!row) throw notFound();
  return {
    id: row.id,
    assignmentId: row.assignmentId,
    structureName: row.assignment?.snapshot?.name ?? "Assigned fees",
    institutionName: row.assignment?.enrollment?.institution?.name ?? null,
    className: classLabel(row.assignment?.enrollment?.schoolClass),
    academicYear: row.assignment?.academicYear ?? null,
    currency: row.assignment?.currency ?? "INR",
    status: row.status,
    amountMinor: row.amountMinor,
    paidOn: row.paidOn,
    method: row.method,
    reference: row.reference,
    remarks: row.remarks,
    receiptNumber: row.receiptNumber,
    createdAt: row.createdAt,
    reversedAt: row.reversal?.createdAt ?? null,
    allocations: row.allocations
      .sort((a, b) => (a.installment?.position ?? 0) - (b.installment?.position ?? 0))
      .map((al) => ({
        installmentId: al.installmentId,
        label: al.installment?.label ?? "Installment",
        dueOn: al.installment?.dueOn ?? null,
        amountMinor: al.amountMinor,
      })),
  };
}

export async function listStudentReceipts(user, { academicYear, page = 1 } = {}) {
  const limit = 20;
  const where = {
    institutionId: user.institutionId,
    receiptNumber: { not: null },
    assignment: {
      institutionId: user.institutionId,
      studentId: user.id,
      ...(academicYear && { academicYear }),
    },
  };
  const [total, rows] = await Promise.all([
    prisma.feePayment.count({ where }),
    prisma.feePayment.findMany({
      where,
      orderBy: [{ paidOn: "desc" }, { createdAt: "desc" }, { id: "desc" }],
      skip: (page - 1) * limit,
      take: limit,
      include: {
        assignment: { select: { id: true, academicYear: true, currency: true, snapshot: true } },
        reversal: { select: { createdAt: true } },
      },
    }),
  ]);
  return {
    page,
    total,
    hasMore: (page - 1) * limit + rows.length < total,
    receipts: rows.map((row) => ({
      id: row.id,
      assignmentId: row.assignmentId,
      structureName: row.assignment?.snapshot?.name ?? "Assigned fees",
      academicYear: row.assignment?.academicYear ?? null,
      currency: row.assignment?.currency ?? "INR",
      receiptNumber: row.receiptNumber,
      status: row.status,
      amountMinor: row.amountMinor,
      paidOn: row.paidOn,
      method: row.method,
      reference: row.reference,
      issuedAt: row.receiptSnapshot?.issuedAt ?? row.createdAt,
      reversedAt: row.reversal?.createdAt ?? null,
    })),
  };
}

export async function listAssignments(
  user,
  { studentId, classId, academicYear, status, overdueOnly = false, search = "", sort = "assigned_desc", page = 1, limit = 20 }
) {
  const { institutionId } = user;
  const studentFilter = studentId ? Prisma.sql`AND a.student_id = ${studentId}::uuid` : Prisma.empty;
  const classFilter = classId ? Prisma.sql`AND a.class_id = ${classId}::uuid` : Prisma.empty;
  const yearFilter = academicYear ? Prisma.sql`AND a.academic_year = ${academicYear}` : Prisma.empty;
  const searchTerm = search.trim();
  const searchFilter = searchTerm
    ? Prisma.sql`AND (
        st.full_name ILIKE ${"%" + searchTerm + "%"}
        OR COALESCE(sd.student_number, '') ILIKE ${"%" + searchTerm + "%"}
        OR COALESCE(a.snapshot->>'name', '') ILIKE ${"%" + searchTerm + "%"}
      )`
    : Prisma.empty;
  const statusFilter = status ? Prisma.sql`AND c.status = ${status}` : Prisma.empty;
  const overdueFilter = overdueOnly ? Prisma.sql`AND c."overdueMinor" > 0` : Prisma.empty;

  let orderBySql;
  switch (sort) {
    case "name_asc":
      orderBySql = Prisma.sql`ORDER BY c."studentName" ASC, c.id ASC`;
      break;
    case "name_desc":
      orderBySql = Prisma.sql`ORDER BY c."studentName" DESC, c.id DESC`;
      break;
    case "outstanding_desc":
      orderBySql = Prisma.sql`ORDER BY c."outstandingMinor" DESC, c."overdueMinor" DESC, c."studentName" ASC`;
      break;
    case "due_asc":
      orderBySql = Prisma.sql`ORDER BY c."nextDueOn" ASC NULLS LAST, c."outstandingMinor" DESC`;
      break;
    default:
      orderBySql = Prisma.sql`ORDER BY c."assignedAt" DESC, c.id DESC`;
      break;
  }

  const offset = (page - 1) * limit;
  const rows = await prisma.$queryRaw`
    WITH base AS (
      SELECT a.id, a.student_id AS "studentId", a.class_id AS "classId", a.academic_year AS "academicYear",
        a.currency, a.original_minor AS "originalMinor", a.snapshot, a.assigned_at AS "assignedAt",
        st.full_name AS "studentName", sd.student_number AS "studentNumber",
        TRIM(CONCAT(cl.name, CASE WHEN cl.division IS NOT NULL AND cl.division <> '' THEN ' ' || cl.division ELSE '' END)) AS "className",
        COALESCE(a.snapshot->>'name', 'Assigned fees') AS "structureName"
      FROM fee_assignments a
      JOIN profiles st ON st.id = a.student_id AND st.institution_id = a.institution_id
      LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
      JOIN classes cl ON cl.id = a.class_id AND cl.institution_id = a.institution_id
      WHERE a.institution_id = ${institutionId}::uuid
        ${studentFilter} ${classFilter} ${yearFilter} ${searchFilter}
    ), adjustments AS (
      SELECT x.installment_id,
        SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE 0 END) AS charges,
        SUM(CASE WHEN x.kind <> 'CHARGE' THEN x.amount_minor ELSE 0 END) AS concessions
      FROM fee_adjustments x
      JOIN fee_installments i ON i.id = x.installment_id
      JOIN base b ON b.id = i.assignment_id
      WHERE x.institution_id = ${institutionId}::uuid
      GROUP BY x.installment_id
    ), allocations AS (
      SELECT x.installment_id, SUM(x.amount_minor) AS paid
      FROM fee_payment_allocations x
      JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
      JOIN base b ON b.id = x.assignment_id
      WHERE x.institution_id = ${institutionId}::uuid
      GROUP BY x.installment_id
    ), inst_totals AS (
      SELECT b.id AS assignment_id, i.due_on,
        (i.original_minor + COALESCE(ad.charges, 0) - COALESCE(ad.concessions, 0)) AS payable,
        COALESCE(ad.concessions, 0) AS concessions,
        COALESCE(ad.charges, 0) AS charges,
        COALESCE(al.paid, 0) AS paid,
        (i.original_minor + COALESCE(ad.charges, 0) - COALESCE(ad.concessions, 0) - COALESCE(al.paid, 0)) AS outstanding
      FROM base b
      JOIN fee_installments i ON i.assignment_id = b.id
      LEFT JOIN adjustments ad ON ad.installment_id = i.id
      LEFT JOIN allocations al ON al.installment_id = i.id
    ), computed AS (
      SELECT b.*,
        COALESCE(SUM(t.concessions), 0) AS "concessionsMinor",
        COALESCE(SUM(t.charges), 0) AS "chargesMinor",
        COALESCE(SUM(t.payable), 0) AS "payableMinor",
        COALESCE(SUM(t.paid), 0) AS "paidMinor",
        COALESCE(SUM(t.outstanding), 0) AS "outstandingMinor",
        COALESCE(SUM(CASE WHEN t.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date THEN t.outstanding ELSE 0 END), 0) AS "overdueMinor",
        MIN(CASE WHEN t.outstanding > 0 THEN t.due_on END) AS "nextDueOn",
        CASE
          WHEN COALESCE(SUM(t.outstanding), 0) = 0 THEN 'PAID'
          WHEN COALESCE(SUM(t.paid), 0) = 0 THEN 'UNPAID'
          ELSE 'PARTIALLY_PAID'
        END AS status
      FROM base b
      LEFT JOIN inst_totals t ON t.assignment_id = b.id
      GROUP BY b.id, b."studentId", b."classId", b."academicYear", b.currency, b."originalMinor", b.snapshot,
        b."assignedAt", b."studentName", b."studentNumber", b."className", b."structureName"
    )
    SELECT c.*,
      COUNT(*) OVER()::int AS "totalCount"
    FROM computed c
    WHERE 1=1 ${statusFilter} ${overdueFilter}
    ${orderBySql}
    LIMIT ${limit} OFFSET ${offset}
  `;

  const total = rows[0]?.totalCount ?? 0;
  return {
    page,
    limit,
    total,
    hasMore: offset + rows.length < total,
    assignments: rows.map(({ totalCount: _t, ...row }) => ({
      ...row,
      concessionsMinor: toNum(row.concessionsMinor),
      chargesMinor: toNum(row.chargesMinor),
      payableMinor: toNum(row.payableMinor),
      paidMinor: toNum(row.paidMinor),
      outstandingMinor: toNum(row.outstandingMinor),
      overdueMinor: toNum(row.overdueMinor),
    })),
  };
}

export async function listFeeStudents(
  user,
  { classId, academicYear, status, overdueOnly = false, search = "", sort = "name_asc", page = 1, limit = 20 }
) {
  const { institutionId } = user;
  const classFilter = classId ? Prisma.sql`AND e.class_id = ${classId}::uuid` : Prisma.empty;
  const yearClassFilter = academicYear ? Prisma.sql`AND cl.academic_year = ${academicYear}` : Prisma.empty;
  const assignmentYearFilter = academicYear ? Prisma.sql`AND a.academic_year = ${academicYear}` : Prisma.empty;
  const searchTerm = search.trim();
  const searchFilter = searchTerm
    ? Prisma.sql`AND (
        p.full_name ILIKE ${"%" + searchTerm + "%"}
        OR COALESCE(sd.student_number, '') ILIKE ${"%" + searchTerm + "%"}
        OR p.email ILIKE ${"%" + searchTerm + "%"}
      )`
    : Prisma.empty;
  const statusFilter = status ? Prisma.sql`AND c.status = ${status}` : Prisma.empty;
  const overdueFilter = overdueOnly ? Prisma.sql`AND c."overdueMinor" > 0` : Prisma.empty;

  let orderBySql;
  switch (sort) {
    case "name_desc":
      orderBySql = Prisma.sql`ORDER BY c."fullName" DESC, c."studentId" DESC`;
      break;
    case "outstanding_desc":
      orderBySql = Prisma.sql`ORDER BY c."outstandingMinor" DESC, c."overdueMinor" DESC, c."fullName" ASC`;
      break;
    case "due_asc":
      orderBySql = Prisma.sql`ORDER BY c."nextDueOn" ASC NULLS LAST, c."outstandingMinor" DESC, c."fullName" ASC`;
      break;
    default:
      orderBySql = Prisma.sql`ORDER BY c."fullName" ASC, c."studentId" ASC`;
      break;
  }

  const offset = (page - 1) * limit;
  const rows = await prisma.$queryRaw`
    WITH students AS (
      SELECT e.student_id AS "studentId", e.class_id AS "classId",
        p.full_name AS "fullName", p.email, sd.student_number AS "studentNumber",
        TRIM(CONCAT(cl.name, CASE WHEN cl.division IS NOT NULL AND cl.division <> '' THEN ' ' || cl.division ELSE '' END)) AS "className",
        cl.academic_year AS "academicYear"
      FROM enrollments e
      JOIN profiles p ON p.id = e.student_id AND p.institution_id = e.institution_id
      LEFT JOIN student_details sd ON sd.profile_id = p.id AND sd.institution_id = p.institution_id
      JOIN classes cl ON cl.id = e.class_id AND cl.institution_id = e.institution_id
      WHERE e.institution_id = ${institutionId}::uuid
        AND e.is_active = true
        AND p.role = 'STUDENT'
        AND p.is_active = true
        ${classFilter} ${yearClassFilter} ${searchFilter}
    ), adjustments AS (
      SELECT x.installment_id,
        SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
      FROM fee_adjustments x
      JOIN fee_installments i ON i.id = x.installment_id
      JOIN fee_assignments a ON a.id = i.assignment_id
      WHERE x.institution_id = ${institutionId}::uuid ${assignmentYearFilter}
      GROUP BY x.installment_id
    ), allocations AS (
      SELECT x.installment_id, SUM(x.amount_minor) AS paid
      FROM fee_payment_allocations x
      JOIN fee_payments pay ON pay.id = x.payment_id AND pay.status = 'CONFIRMED'
      JOIN fee_assignments a ON a.id = x.assignment_id
      WHERE x.institution_id = ${institutionId}::uuid ${assignmentYearFilter}
      GROUP BY x.installment_id
    ), student_assignments AS (
      SELECT a.student_id, a.class_id, a.id AS assignment_id, a.original_minor, a.assigned_at,
        i.due_on,
        (i.original_minor + COALESCE(ad.net, 0)) AS payable,
        COALESCE(al.paid, 0) AS paid,
        (i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)) AS outstanding
      FROM fee_assignments a
      JOIN fee_installments i ON i.assignment_id = a.id
      LEFT JOIN adjustments ad ON ad.installment_id = i.id
      LEFT JOIN allocations al ON al.installment_id = i.id
      WHERE a.institution_id = ${institutionId}::uuid ${assignmentYearFilter}
    ), computed AS (
      SELECT s.*,
        COUNT(DISTINCT sa.assignment_id)::int AS "assignmentCount",
        (ARRAY_AGG(sa.assignment_id ORDER BY sa.assigned_at DESC) FILTER (WHERE sa.assignment_id IS NOT NULL))[1] AS "primaryAssignmentId",
        COALESCE(SUM(i_orig.original_minor), 0) AS "assignedMinor",
        COALESCE(SUM(sa.payable), 0) AS "payableMinor",
        COALESCE(SUM(sa.paid), 0) AS "paidMinor",
        COALESCE(SUM(sa.outstanding), 0) AS "outstandingMinor",
        COALESCE(SUM(CASE WHEN sa.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date THEN sa.outstanding ELSE 0 END), 0) AS "overdueMinor",
        MIN(CASE WHEN sa.outstanding > 0 THEN sa.due_on END) AS "nextDueOn",
        CASE
          WHEN COUNT(sa.assignment_id) = 0 THEN 'UNASSIGNED'
          WHEN COALESCE(SUM(sa.outstanding), 0) = 0 THEN 'PAID'
          WHEN COALESCE(SUM(sa.paid), 0) = 0 THEN 'UNPAID'
          ELSE 'PARTIALLY_PAID'
        END AS status
      FROM students s
      LEFT JOIN student_assignments sa ON sa.student_id = s."studentId" AND sa.class_id = s."classId"
      LEFT JOIN LATERAL (SELECT sa.payable AS _x, 0 AS original_minor) i_orig ON false
      GROUP BY s."studentId", s."classId", s."fullName", s.email, s."studentNumber", s."className", s."academicYear"
    )
    SELECT c.*,
      COALESCE((
        SELECT SUM(fa.original_minor)
        FROM fee_assignments fa
        WHERE fa.institution_id = ${institutionId}::uuid
          AND fa.student_id = c."studentId"
          AND fa.class_id = c."classId"
          ${academicYear ? Prisma.sql`AND fa.academic_year = ${academicYear}` : Prisma.empty}
      ), 0)::text AS "originalAssignedMinor",
      COUNT(*) OVER()::int AS "totalCount"
    FROM computed c
    WHERE 1=1 ${statusFilter} ${overdueFilter}
    ${orderBySql}
    LIMIT ${limit} OFFSET ${offset}
  `;

  const total = rows[0]?.totalCount ?? 0;
  return {
    page,
    limit,
    total,
    hasMore: offset + rows.length < total,
    students: rows.map(({ totalCount: _t, assignedMinor: _a, originalAssignedMinor, ...row }) => ({
      ...row,
      assignedMinor: toNum(originalAssignedMinor),
      payableMinor: toNum(row.payableMinor),
      paidMinor: toNum(row.paidMinor),
      outstandingMinor: toNum(row.outstandingMinor),
      overdueMinor: toNum(row.overdueMinor),
    })),
  };
}

export async function studentFeeAccount(user, studentId, { academicYear } = {}) {
  const { institutionId } = user;
  const student = await prisma.profile.findFirst({
    where: { id: studentId, institutionId, role: "STUDENT" },
    select: {
      id: true,
      fullName: true,
      email: true,
      phone: true,
      studentDetails: { select: { studentNumber: true } },
      enrollments: {
        where: { isActive: true },
        include: { schoolClass: { select: { id: true, name: true, division: true, academicYear: true } } },
        take: 1,
      },
    },
  });
  if (!student) throw notFound();

  const assignments = await prisma.feeAssignment.findMany({
    where: { institutionId, studentId, ...(academicYear && { academicYear }) },
    orderBy: [{ assignedAt: "desc" }, { id: "desc" }],
    include: assignmentDetails,
  });

  const serialized = assignments.map((row) => serializeAssignment(row, { includeInternalAudit: true }));
  const payableMinor = sum(serialized, "payableMinor");
  const paidMinor = sum(serialized, "paidMinor");
  const outstandingMinor = sum(serialized, "outstandingMinor");
  const overdueMinor = sum(serialized, "overdueMinor");
  const originalMinor = sum(serialized, "originalMinor");
  const concessionsMinor = sum(serialized, "concessionsMinor");
  const chargesMinor = sum(serialized, "chargesMinor");
  const enrollment = student.enrollments[0];

  return {
    student: {
      id: student.id,
      fullName: student.fullName,
      email: student.email,
      phone: student.phone,
      studentNumber: student.studentDetails?.studentNumber ?? null,
      classId: enrollment?.schoolClass?.id ?? null,
      className: classLabel(enrollment?.schoolClass),
      academicYear: enrollment?.schoolClass?.academicYear ?? null,
    },
    summary: {
      currency: serialized[0]?.currency ?? "INR",
      assignmentCount: serialized.length,
      originalMinor,
      concessionsMinor,
      chargesMinor,
      payableMinor,
      paidMinor,
      outstandingMinor,
      overdueMinor,
      status:
        serialized.length === 0
          ? "UNASSIGNED"
          : outstandingMinor === 0
            ? "PAID"
            : paidMinor === 0
              ? "UNPAID"
              : "PARTIALLY_PAID",
    },
    assignments: serialized,
  };
}

async function loadAssignment(db, institutionId, id, studentId) {
  const assignment = await db.feeAssignment.findFirst({
    where: { id, institutionId, ...(studentId && { studentId }) },
    include: assignmentDetails,
  });
  if (!assignment) throw notFound();
  return assignment;
}

export const assignmentDetailsFor = (user, id, studentId) =>
  prisma.$transaction(
    async (tx) =>
      serializeAssignment(await loadAssignment(tx, user.institutionId, id, studentId), {
        includeInternalAudit: !studentId,
      }),
    { isolationLevel: "RepeatableRead" }
  );

export async function listAdminPayments(
  user,
  { from, to, academicYear, classId, studentId, method, status, search = "", page = 1, limit = 20 } = {}
) {
  const { institutionId } = user;
  const searchTerm = search.trim();
  const where = {
    institutionId,
    ...(method && { method }),
    ...(status && { status }),
    ...((from || to) && {
      paidOn: {
        ...(from && { gte: date(from) }),
        ...(to && { lte: date(to) }),
      },
    }),
    assignment: {
      institutionId,
      ...(academicYear && { academicYear }),
      ...(classId && { classId }),
      ...(studentId && { studentId }),
    },
    ...(searchTerm && {
      OR: [
        { receiptNumber: { contains: searchTerm, mode: "insensitive" } },
        { reference: { contains: searchTerm, mode: "insensitive" } },
        { assignment: { enrollment: { student: { fullName: { contains: searchTerm, mode: "insensitive" } } } } },
        {
          assignment: {
            enrollment: {
              student: { studentDetails: { studentNumber: { contains: searchTerm, mode: "insensitive" } } },
            },
          },
        },
      ],
    }),
  };

  const [total, rows] = await Promise.all([
    prisma.feePayment.count({ where }),
    prisma.feePayment.findMany({
      where,
      orderBy: [{ paidOn: "desc" }, { createdAt: "desc" }, { id: "desc" }],
      skip: (page - 1) * limit,
      take: limit,
      include: {
        recorder: { select: { fullName: true } },
        reversal: {
          select: { createdAt: true, reason: true, approver: { select: { fullName: true } } },
        },
        allocations: { include: { installment: { select: { id: true, label: true, position: true } } } },
        assignment: {
          select: {
            id: true,
            academicYear: true,
            currency: true,
            classId: true,
            studentId: true,
            snapshot: true,
            enrollment: {
              select: {
                schoolClass: { select: { name: true, division: true } },
                student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } },
              },
            },
          },
        },
      },
    }),
  ]);

  return {
    page,
    limit,
    total,
    hasMore: (page - 1) * limit + rows.length < total,
    payments: rows.map((row) => ({
      id: row.id,
      assignmentId: row.assignmentId,
      structureName: row.assignment?.snapshot?.name ?? "Assigned fees",
      academicYear: row.assignment?.academicYear ?? null,
      currency: row.assignment?.currency ?? "INR",
      studentId: row.assignment?.studentId ?? null,
      studentName: row.assignment?.enrollment?.student?.fullName ?? null,
      studentNumber: row.assignment?.enrollment?.student?.studentDetails?.studentNumber ?? null,
      classId: row.assignment?.classId ?? null,
      className: classLabel(row.assignment?.enrollment?.schoolClass),
      amountMinor: row.amountMinor,
      paidOn: row.paidOn,
      method: row.method,
      reference: row.reference,
      remarks: row.remarks,
      receiptNumber: row.receiptNumber,
      status: row.status,
      recorderName: row.recorder?.fullName ?? null,
      createdAt: row.createdAt,
      reversedAt: row.reversal?.createdAt ?? null,
      reversalReason: row.reversal?.reason ?? null,
      reversedByName: row.reversal?.approver?.fullName ?? null,
      allocations: row.allocations
        .sort((a, b) => (a.installment?.position ?? 0) - (b.installment?.position ?? 0))
        .map((al) => ({
          installmentId: al.installmentId,
          label: al.installment?.label ?? "Installment",
          amountMinor: al.amountMinor,
        })),
    })),
  };
}

export async function adminPaymentDetails(user, id) {
  const row = await prisma.feePayment.findFirst({
    where: { id, institutionId: user.institutionId },
    include: {
      recorder: { select: { fullName: true } },
      reversal: {
        select: { createdAt: true, reason: true, approver: { select: { fullName: true } } },
      },
      allocations: { include: { installment: { select: { id: true, label: true, dueOn: true, position: true } } } },
      assignment: {
        select: {
          id: true,
          academicYear: true,
          currency: true,
          classId: true,
          studentId: true,
          snapshot: true,
          enrollment: {
            select: {
              schoolClass: { select: { name: true, division: true } },
              student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } },
            },
          },
        },
      },
    },
  });
  if (!row) throw notFound();
  return {
    id: row.id,
    assignmentId: row.assignmentId,
    structureName: row.assignment?.snapshot?.name ?? "Assigned fees",
    academicYear: row.assignment?.academicYear ?? null,
    currency: row.assignment?.currency ?? "INR",
    studentId: row.assignment?.studentId ?? null,
    studentName: row.assignment?.enrollment?.student?.fullName ?? null,
    studentNumber: row.assignment?.enrollment?.student?.studentDetails?.studentNumber ?? null,
    classId: row.assignment?.classId ?? null,
    className: classLabel(row.assignment?.enrollment?.schoolClass),
    amountMinor: row.amountMinor,
    paidOn: row.paidOn,
    method: row.method,
    reference: row.reference,
    remarks: row.remarks,
    receiptNumber: row.receiptNumber,
    status: row.status,
    recorderName: row.recorder?.fullName ?? null,
    createdAt: row.createdAt,
    reversedAt: row.reversal?.createdAt ?? null,
    reversalReason: row.reversal?.reason ?? null,
    reversedByName: row.reversal?.approver?.fullName ?? null,
    allocations: row.allocations
      .sort((a, b) => (a.installment?.position ?? 0) - (b.installment?.position ?? 0))
      .map((al) => ({
        installmentId: al.installmentId,
        label: al.installment?.label ?? "Installment",
        dueOn: al.installment?.dueOn ?? null,
        amountMinor: al.amountMinor,
      })),
  };
}

export async function listOutstandingFees(
  user,
  { classId, academicYear, overdueOnly = false, search = "", page = 1, limit = 20 } = {}
) {
  const { institutionId } = user;
  const classFilter = classId ? Prisma.sql`AND a.class_id = ${classId}::uuid` : Prisma.empty;
  const yearFilter = academicYear ? Prisma.sql`AND a.academic_year = ${academicYear}` : Prisma.empty;
  const searchTerm = search.trim();
  const searchFilter = searchTerm
    ? Prisma.sql`AND (
        st.full_name ILIKE ${"%" + searchTerm + "%"}
        OR COALESCE(sd.student_number, '') ILIKE ${"%" + searchTerm + "%"}
        OR COALESCE(a.snapshot->>'name', '') ILIKE ${"%" + searchTerm + "%"}
      )`
    : Prisma.empty;
  const havingFilter = overdueOnly
    ? Prisma.sql`AND c."overdueMinor" > 0`
    : Prisma.sql`AND c."outstandingMinor" > 0`;
  const offset = (page - 1) * limit;

  const [rows, [summaryRow]] = await Promise.all([
    prisma.$queryRaw`
      WITH base AS (
        SELECT a.id AS "assignmentId", a.student_id AS "studentId", a.class_id AS "classId",
          a.academic_year AS "academicYear", a.currency,
          COALESCE(a.snapshot->>'name', 'Assigned fees') AS "structureName",
          st.full_name AS "studentName", sd.student_number AS "studentNumber",
          TRIM(CONCAT(cl.name, CASE WHEN cl.division IS NOT NULL AND cl.division <> '' THEN ' ' || cl.division ELSE '' END)) AS "className"
        FROM fee_assignments a
        JOIN profiles st ON st.id = a.student_id AND st.institution_id = a.institution_id
        LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
        JOIN classes cl ON cl.id = a.class_id AND cl.institution_id = a.institution_id
        WHERE a.institution_id = ${institutionId}::uuid ${classFilter} ${yearFilter} ${searchFilter}
      ), adjustments AS (
        SELECT x.installment_id, SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
        FROM fee_adjustments x JOIN fee_installments i ON i.id = x.installment_id
        JOIN base b ON b."assignmentId" = i.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), allocations AS (
        SELECT x.installment_id, SUM(x.amount_minor) AS paid
        FROM fee_payment_allocations x JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
        JOIN base b ON b."assignmentId" = x.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), inst AS (
        SELECT b."assignmentId", i.due_on,
          (i.original_minor + COALESCE(ad.net, 0)) AS payable,
          COALESCE(al.paid, 0) AS paid,
          (i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)) AS outstanding
        FROM base b
        JOIN fee_installments i ON i.assignment_id = b."assignmentId"
        LEFT JOIN adjustments ad ON ad.installment_id = i.id
        LEFT JOIN allocations al ON al.installment_id = i.id
      ), computed AS (
        SELECT b.*,
          COALESCE(SUM(t.payable), 0) AS "payableMinor",
          COALESCE(SUM(t.paid), 0) AS "paidMinor",
          COALESCE(SUM(t.outstanding), 0) AS "outstandingMinor",
          COALESCE(SUM(CASE WHEN t.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date THEN t.outstanding ELSE 0 END), 0) AS "overdueMinor",
          COUNT(*) FILTER (WHERE t.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date AND t.outstanding > 0)::int AS "overdueInstallmentCount",
          MIN(CASE WHEN t.outstanding > 0 THEN t.due_on END) AS "nextDueOn",
          MAX(n.created_at) AS "lastReminderAt"
        FROM base b
        JOIN inst t ON t."assignmentId" = b."assignmentId"
        LEFT JOIN notifications n ON n.institution_id = ${institutionId}::uuid
          AND n.recipient_id = b."studentId"
          AND n.type = 'FEE_BALANCE_REMINDER'
        GROUP BY b."assignmentId", b."studentId", b."classId", b."academicYear", b.currency,
          b."structureName", b."studentName", b."studentNumber", b."className"
      )
      SELECT c.*, COUNT(*) OVER()::int AS "totalCount"
      FROM computed c
      WHERE 1=1 ${havingFilter}
      ORDER BY c."overdueMinor" DESC, c."outstandingMinor" DESC, c."nextDueOn" ASC NULLS LAST
      LIMIT ${limit} OFFSET ${offset}
    `,
    prisma.$queryRaw`
      WITH base AS (
        SELECT a.id AS assignment_id, a.student_id
        FROM fee_assignments a
        JOIN profiles st ON st.id = a.student_id AND st.institution_id = a.institution_id
        LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
        WHERE a.institution_id = ${institutionId}::uuid ${classFilter} ${yearFilter} ${searchFilter}
      ), adjustments AS (
        SELECT x.installment_id, SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
        FROM fee_adjustments x JOIN fee_installments i ON i.id = x.installment_id
        JOIN base b ON b.assignment_id = i.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), allocations AS (
        SELECT x.installment_id, SUM(x.amount_minor) AS paid
        FROM fee_payment_allocations x JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
        JOIN base b ON b.assignment_id = x.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), inst AS (
        SELECT b.assignment_id, b.student_id, i.due_on,
          (i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)) AS outstanding
        FROM base b
        JOIN fee_installments i ON i.assignment_id = b.assignment_id
        LEFT JOIN adjustments ad ON ad.installment_id = i.id
        LEFT JOIN allocations al ON al.installment_id = i.id
      ), per_acc AS (
        SELECT assignment_id, student_id,
          SUM(outstanding) AS outstanding,
          SUM(CASE WHEN due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date THEN outstanding ELSE 0 END) AS overdue,
          COUNT(*) FILTER (WHERE due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date AND outstanding > 0) AS overdue_inst
        FROM inst GROUP BY assignment_id, student_id
      )
      SELECT COALESCE(SUM(outstanding), 0)::text AS "totalOutstandingMinor",
        COALESCE(SUM(overdue), 0)::text AS "totalOverdueMinor",
        COUNT(*) FILTER (WHERE outstanding > 0)::int AS "accountsCount",
        COUNT(*) FILTER (WHERE overdue > 0)::int AS "overdueAccountsCount",
        COALESCE(SUM(overdue_inst), 0)::int AS "overdueInstallmentCount"
      FROM per_acc
    `,
  ]);

  const total = rows[0]?.totalCount ?? 0;
  return {
    page,
    limit,
    total,
    hasMore: offset + rows.length < total,
    summary: {
      currency: "INR",
      totalOutstandingMinor: toNum(summaryRow?.totalOutstandingMinor),
      totalOverdueMinor: toNum(summaryRow?.totalOverdueMinor),
      accountsCount: toNum(summaryRow?.accountsCount),
      overdueAccountsCount: toNum(summaryRow?.overdueAccountsCount),
      overdueInstallmentCount: toNum(summaryRow?.overdueInstallmentCount),
    },
    rows: rows.map(({ totalCount: _t, ...row }) => ({
      ...row,
      payableMinor: toNum(row.payableMinor),
      paidMinor: toNum(row.paidMinor),
      outstandingMinor: toNum(row.outstandingMinor),
      overdueMinor: toNum(row.overdueMinor),
      cooldownActive: row.lastReminderAt
        ? Date.now() - new Date(row.lastReminderAt).getTime() < 86_400_000
        : false,
    })),
  };
}

export async function listAdminReceipts(
  user,
  { search = "", academicYear, classId, status, page = 1, limit = 20 } = {}
) {
  const { institutionId } = user;
  const searchTerm = search.trim();
  const where = {
    institutionId,
    receiptNumber: { not: null },
    ...(status && { status }),
    assignment: {
      institutionId,
      ...(academicYear && { academicYear }),
      ...(classId && { classId }),
    },
    ...(searchTerm && {
      OR: [
        { receiptNumber: { contains: searchTerm, mode: "insensitive" } },
        { reference: { contains: searchTerm, mode: "insensitive" } },
        { assignment: { enrollment: { student: { fullName: { contains: searchTerm, mode: "insensitive" } } } } },
        {
          assignment: {
            enrollment: {
              student: { studentDetails: { studentNumber: { contains: searchTerm, mode: "insensitive" } } },
            },
          },
        },
      ],
    }),
  };

  const [total, rows] = await Promise.all([
    prisma.feePayment.count({ where }),
    prisma.feePayment.findMany({
      where,
      orderBy: [{ paidOn: "desc" }, { createdAt: "desc" }, { id: "desc" }],
      skip: (page - 1) * limit,
      take: limit,
      include: {
        reversal: { select: { createdAt: true } },
        assignment: {
          select: {
            id: true,
            academicYear: true,
            currency: true,
            studentId: true,
            classId: true,
            snapshot: true,
            enrollment: {
              select: {
                schoolClass: { select: { name: true, division: true } },
                student: { select: { fullName: true, studentDetails: { select: { studentNumber: true } } } },
              },
            },
          },
        },
      },
    }),
  ]);

  return {
    page,
    limit,
    total,
    hasMore: (page - 1) * limit + rows.length < total,
    receipts: rows.map((row) => ({
      id: row.id,
      assignmentId: row.assignmentId,
      receiptNumber: row.receiptNumber,
      studentId: row.assignment?.studentId ?? null,
      studentName: row.assignment?.enrollment?.student?.fullName ?? null,
      studentNumber: row.assignment?.enrollment?.student?.studentDetails?.studentNumber ?? null,
      classId: row.assignment?.classId ?? null,
      className: classLabel(row.assignment?.enrollment?.schoolClass),
      structureName: row.assignment?.snapshot?.name ?? "Assigned fees",
      academicYear: row.assignment?.academicYear ?? null,
      currency: row.assignment?.currency ?? "INR",
      amountMinor: row.amountMinor,
      paidOn: row.paidOn,
      method: row.method,
      status: row.status,
      issuedAt: row.receiptSnapshot?.issuedAt ?? row.createdAt,
      reversedAt: row.reversal?.createdAt ?? null,
    })),
  };
}

export async function listReminders(user, query = {}) {
  const result = await listOutstandingFees(user, query);
  return {
    page: result.page,
    limit: result.limit,
    total: result.total,
    hasMore: result.hasMore,
    summary: result.summary,
    eligibleAccounts: result.rows,
  };
}

function verifyAllocation(assignment, items) {
  const installments = new Map(balances(assignment, today()).installments.map((item) => [item.id, item]));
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
  return {
    currency: assignment.currency,
    fee: assignment.snapshot.name,
    academicYear: assignment.academicYear,
    institutionName: institution.name,
    className: [schoolClass.name, schoolClass.division].filter(Boolean).join(" "),
    studentName: student.fullName,
    studentNumber: student.studentDetails?.studentNumber ?? null,
    recorder: recorder?.fullName ?? null,
    issuedAt: new Date().toISOString(),
    outstandingMinor: balances(assignment, today()).outstandingMinor - amountMinor,
    allocations: allocations.map(({ installmentId, amountMinor: allocatedMinor }) => ({
      label: assignment.installments.find((item) => item.id === installmentId).label,
      amountMinor: allocatedMinor,
    })),
  };
}

export const recordPayment = (user, input) =>
  transaction(
    async (tx) => {
      const { institutionId, id: recordedBy } = user;
      const { idempotencyKey, assignmentId, amountMinor, paidOn, method, allocations, reference, remarks } = input;
      const requestDigest = createHash("sha256").update(JSON.stringify(input)).digest("hex");
      const prior = await tx.feePayment.findUnique({
        where: { institutionId_idempotencyKey: { institutionId, idempotencyKey } },
      });
      if (prior) {
        if (prior.requestDigest !== requestDigest)
          throw conflict("This payment reference was already used for another request");
        return prior;
      }
      if (paidOn > today() || sum(allocations, "amountMinor") !== amountMinor) {
        throw new AppError("Use a current or past payment date and allocation amounts that match the payment", 422);
      }
      if (
        reference &&
        (await tx.feePayment.findFirst({
          where: { institutionId, method, reference, status: { not: "REVERSED" } },
          select: { id: true },
        }))
      )
        throw conflict("This transaction reference was already recorded");
      const assignment = await loadAssignment(tx, institutionId, assignmentId);
      verifyAllocation(assignment, allocations);
      const status = method === "CHEQUE" ? "PENDING_CLEARANCE" : "CONFIRMED";
      const row = await tx.feePayment.create({
        data: {
          institutionId,
          assignmentId,
          recordedBy,
          idempotencyKey,
          requestDigest,
          amountMinor,
          paidOn: date(paidOn),
          method,
          reference,
          remarks,
          status,
        },
      });
      await tx.feePaymentAllocation.createMany({
        data: allocations.map((item) => ({ ...item, institutionId, assignmentId, paymentId: row.id })),
      });
      const posted =
        status === "CONFIRMED"
          ? await tx.feePayment.update({
              where: { id: row.id },
              data: {
                receiptNumber: receiptNumber(row.id),
                receiptSnapshot: await receiptSnapshot(tx, assignment, allocations, amountMinor, recordedBy),
              },
            })
          : row;
      await audit(tx, user, "FEE_PAYMENT_RECORDED", "FeePayment", row.id);
      await notify(
        tx,
        user,
        assignment.studentId,
        "FEE_PAYMENT_RECORDED",
        "Fee payment recorded",
        status === "CONFIRMED"
          ? "Your institution recorded a fee payment."
          : "Your cheque payment is awaiting clearance."
      );
      return posted;
    },
    prisma,
    true
  );

export const changePayment = (user, id, transition, reason) =>
  transaction(async (tx) => {
    const { institutionId } = user;
    const payment = await tx.feePayment.findFirst({
      where: { id, institutionId },
      include: { allocations: true },
    });
    if (!payment) throw notFound();
    const assignment = await loadAssignment(tx, institutionId, payment.assignmentId);
    let data;
    if (transition === "confirm") {
      if (payment.status !== "PENDING_CLEARANCE") throw conflict("Only a pending cheque payment can be confirmed");
      verifyAllocation(assignment, payment.allocations);
      data = {
        status: "CONFIRMED",
        receiptNumber: receiptNumber(id),
        receiptSnapshot: await receiptSnapshot(
          tx,
          assignment,
          payment.allocations,
          payment.amountMinor,
          payment.recordedBy
        ),
      };
    } else {
      if (payment.status === "REVERSED") throw conflict("Payment already reversed");
      await tx.feePaymentReversal.create({ data: { paymentId: id, institutionId, reversedBy: user.id, reason } });
      data = { status: "REVERSED" };
    }
    const updated = await tx.feePayment.update({ where: { id }, data });
    await audit(tx, user, "FEE_PAYMENT_" + data.status, "FeePayment", id);
    await notify(
      tx,
      user,
      assignment.studentId,
      "FEE_PAYMENT_" + data.status,
      "Fee payment " + data.status.toLowerCase(),
      "Open My Fees to review your updated payment history."
    );
    return updated;
  }, prisma);

export const adjustFees = (user, { assignmentId, installmentId, kind, amountMinor, reason }) =>
  transaction(async (tx) => {
    const { institutionId } = user;
    const assignment = await loadAssignment(tx, institutionId, assignmentId);
    const installment = balances(assignment, today()).installments.find((item) => item.id === installmentId);
    if (!installment) throw notFound();
    if (kind !== "CHARGE" && amountMinor > installment.outstandingMinor)
      throw conflict("Concession exceeds the outstanding amount");
    if (kind === "CHARGE" && installment.payableMinor + amountMinor > 2_147_483_647)
      throw conflict("Charge exceeds the maximum installment balance");
    const row = await tx.feeAdjustment.create({
      data: { institutionId, installmentId, kind, amountMinor, reason, approvedBy: user.id },
    });
    await audit(tx, user, "FEE_ADJUSTMENT_APPROVED", "FeeAdjustment", row.id);
    await notify(
      tx,
      user,
      assignment.studentId,
      "FEE_ADJUSTMENT_APPROVED",
      "Fee adjustment applied",
      "Open My Fees to review your updated balance."
    );
    return row;
  }, prisma);

export async function receiptFor(user, id, studentId) {
  const receipt = await prisma.feePayment.findFirst({
    where: {
      id,
      institutionId: user.institutionId,
      receiptNumber: { not: null },
      ...(studentId && { assignment: { studentId, institutionId: user.institutionId } }),
    },
    select: {
      receiptNumber: true,
      receiptSnapshot: true,
      status: true,
      paidOn: true,
      amountMinor: true,
      method: true,
      reference: true,
    },
  });
  if (!receipt?.receiptSnapshot) throw notFound();
  await audit(prisma, user, "FEE_RECEIPT_GENERATED", "FeePayment", id);
  return receipt;
}

export async function remindFees(user, id) {
  const { studentEmail, reminderData } = await transaction(async (tx) => {
    const { institutionId } = user;
    const assignment = await loadAssignment(tx, institutionId, id);
    const serialized = serializeAssignment(assignment);
    if (serialized.outstandingMinor <= 0)
      throw conflict("This fee assignment has no outstanding balance");
    const prior = await tx.notification.findFirst({
      where: {
        institutionId,
        recipientId: assignment.studentId,
        type: "FEE_BALANCE_REMINDER",
        createdAt: { gte: new Date(Date.now() - 86_400_000) },
      },
      select: { id: true },
    });
    if (prior) throw conflict("This student already received a fee reminder in the last 24 hours");
    await notify(
      tx,
      user,
      assignment.studentId,
      "FEE_BALANCE_REMINDER",
      "Outstanding fees",
      "Please review your outstanding balance and due dates in My Fees."
    );
    await audit(tx, user, "FEE_REMINDER_SENT", "FeeAssignment", id);
    return {
      studentEmail: assignment.enrollment?.student?.email ?? null,
      reminderData: {
        studentName: serialized.studentName ?? "Student",
        studentNumber: serialized.studentNumber ?? null,
        institutionName: serialized.institutionName ?? "Your Institution",
        className: serialized.className ?? null,
        structureName: serialized.snapshot?.name ?? "Fee Assignment",
        academicYear: serialized.academicYear ?? null,
        currency: serialized.currency ?? "INR",
        payableMinor: serialized.payableMinor,
        paidMinor: serialized.paidMinor,
        outstandingMinor: serialized.outstandingMinor,
        overdueMinor: serialized.overdueMinor,
        installments: serialized.installments,
      },
    };
  }, prisma);

  let emailDelivery = "skipped";
  if (studentEmail && isEmailConfigured()) {
    try {
      await sendFeeReminderEmail(studentEmail, reminderData);
      emailDelivery = "sent";
    } catch (error) {
      console.error({
        event: "fee_reminder_email_failed",
        assignmentId: id,
        code: error?.code || "MAIL_DELIVERY_FAILED",
        ...(error?.reason && { reason: error.reason }),
      });
      emailDelivery = "failed";
    }
  }

  return { sent: true, emailDelivery };
}
