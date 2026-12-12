import prisma from "../../config/prisma.js";
import { Prisma } from "@prisma/client";

const toNum = (value) => Number(value ?? 0);

export async function feeDashboard({ institutionId }, { academicYear, classId } = {}) {
  const year = academicYear ? Prisma.sql`AND a.academic_year = ${academicYear}` : Prisma.empty;
  const group = classId ? Prisma.sql`AND a.class_id = ${classId}::uuid` : Prisma.empty;
  const paymentClassFilter = classId ? Prisma.sql`AND a.class_id = ${classId}::uuid` : Prisma.empty;
  const paymentYearFilter = academicYear ? Prisma.sql`AND a.academic_year = ${academicYear}` : Prisma.empty;

  const [
    [summaryRow],
    [clearanceRow],
    yearRows,
    classRows,
    monthlyRows,
    recentPaymentRows,
    upcomingInstallmentRows,
    overdueStudentRows,
    pendingClearanceRows,
  ] = await Promise.all([
    prisma.$queryRaw`
      WITH selected AS (
        SELECT a.id, a.student_id FROM fee_assignments a
        WHERE a.institution_id = ${institutionId}::uuid ${year} ${group}
      ), adjustments AS (
        SELECT x.installment_id, SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
        FROM fee_adjustments x JOIN fee_installments i ON i.id = x.installment_id
        JOIN selected a ON a.id = i.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), allocations AS (
        SELECT x.installment_id, SUM(x.amount_minor) AS paid
        FROM fee_payment_allocations x JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
        JOIN selected a ON a.id = x.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), student AS (
        SELECT a.student_id, SUM(i.original_minor) AS assigned,
          SUM(i.original_minor + COALESCE(ad.net, 0)) AS payable,
          SUM(COALESCE(al.paid, 0)) AS paid,
          SUM(CASE WHEN i.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
            THEN i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0) ELSE 0 END) AS overdue
        FROM selected a JOIN fee_installments i ON i.assignment_id = a.id
        LEFT JOIN adjustments ad ON ad.installment_id = i.id
        LEFT JOIN allocations al ON al.installment_id = i.id
        GROUP BY a.student_id
      )
      SELECT COALESCE(SUM(assigned), 0)::text AS "assignedMinor",
        COALESCE(SUM(payable), 0)::text AS "payableMinor",
        COALESCE(SUM(paid), 0)::text AS "paidMinor",
        COALESCE(SUM(payable - paid), 0)::text AS "outstandingMinor",
        COALESCE(SUM(overdue), 0)::text AS "overdueMinor",
        COUNT(*) FILTER (WHERE payable = paid)::text AS "paidStudents",
        COUNT(*) FILTER (WHERE payable > paid AND paid > 0)::text AS "partialStudents",
        COUNT(*) FILTER (WHERE payable > 0 AND paid = 0)::text AS "unpaidStudents",
        COUNT(*)::text AS "totalStudents"
      FROM student
    `,
    prisma.$queryRaw`
      SELECT COALESCE(SUM(p.amount_minor), 0)::text AS "pendingClearanceMinor",
        COUNT(*)::text AS "pendingClearanceCount"
      FROM fee_payments p
      JOIN fee_assignments a ON a.id = p.assignment_id AND a.institution_id = p.institution_id
      WHERE p.institution_id = ${institutionId}::uuid
        AND p.status = 'PENDING_CLEARANCE'
        ${paymentYearFilter} ${paymentClassFilter}
    `,
    prisma.$queryRaw`
      SELECT DISTINCT academic_year AS "academicYear"
      FROM fee_assignments
      WHERE institution_id = ${institutionId}::uuid
      ORDER BY academic_year DESC
    `,
    prisma.$queryRaw`
      WITH selected AS (
        SELECT a.id, a.class_id, a.student_id, a.academic_year
        FROM fee_assignments a
        WHERE a.institution_id = ${institutionId}::uuid ${year} ${group}
      ), adjustments AS (
        SELECT x.installment_id, SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
        FROM fee_adjustments x JOIN fee_installments i ON i.id = x.installment_id
        JOIN selected a ON a.id = i.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), allocations AS (
        SELECT x.installment_id, SUM(x.amount_minor) AS paid
        FROM fee_payment_allocations x JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
        JOIN selected a ON a.id = x.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      )
      SELECT c.id AS "classId",
        TRIM(CONCAT(c.name, CASE WHEN c.division IS NOT NULL AND c.division <> '' THEN ' ' || c.division ELSE '' END)) AS "className",
        c.academic_year AS "academicYear",
        COUNT(DISTINCT a.student_id)::int AS "studentCount",
        COALESCE(SUM(i.original_minor), 0)::text AS "assignedMinor",
        COALESCE(SUM(i.original_minor + COALESCE(ad.net, 0)), 0)::text AS "payableMinor",
        COALESCE(SUM(COALESCE(al.paid, 0)), 0)::text AS "paidMinor",
        COALESCE(SUM(i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)), 0)::text AS "outstandingMinor",
        COALESCE(SUM(CASE WHEN i.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
          THEN i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0) ELSE 0 END), 0)::text AS "overdueMinor"
      FROM selected a
      JOIN classes c ON c.id = a.class_id AND c.institution_id = ${institutionId}::uuid
      JOIN fee_installments i ON i.assignment_id = a.id
      LEFT JOIN adjustments ad ON ad.installment_id = i.id
      LEFT JOIN allocations al ON al.installment_id = i.id
      GROUP BY c.id, c.name, c.division, c.academic_year
      ORDER BY COALESCE(SUM(i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)), 0) DESC, c.name ASC
      LIMIT 25
    `,
    prisma.$queryRaw`
      SELECT TO_CHAR(DATE_TRUNC('month', p.paid_on), 'YYYY-MM') AS "month",
        COALESCE(SUM(p.amount_minor), 0)::text AS "collectedMinor",
        COUNT(*)::int AS "paymentCount"
      FROM fee_payments p
      JOIN fee_assignments a ON a.id = p.assignment_id AND a.institution_id = p.institution_id
      WHERE p.institution_id = ${institutionId}::uuid
        AND p.status = 'CONFIRMED'
        ${paymentYearFilter} ${paymentClassFilter}
      GROUP BY DATE_TRUNC('month', p.paid_on)
      ORDER BY DATE_TRUNC('month', p.paid_on) ASC
      LIMIT 12
    `,
    prisma.$queryRaw`
      SELECT p.id, p.assignment_id AS "assignmentId", p.amount_minor AS "amountMinor",
        p.paid_on AS "paidOn", p.method, p.status, p.receipt_number AS "receiptNumber",
        p.reference, st.full_name AS "studentName", sd.student_number AS "studentNumber",
        TRIM(CONCAT(c.name, CASE WHEN c.division IS NOT NULL AND c.division <> '' THEN ' ' || c.division ELSE '' END)) AS "className",
        a.snapshot->>'name' AS "structureName", a.currency
      FROM fee_payments p
      JOIN fee_assignments a ON a.id = p.assignment_id AND a.institution_id = p.institution_id
      JOIN profiles st ON st.id = a.student_id AND st.institution_id = a.institution_id
      LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
      JOIN classes c ON c.id = a.class_id AND c.institution_id = a.institution_id
      WHERE p.institution_id = ${institutionId}::uuid
        ${paymentYearFilter} ${paymentClassFilter}
      ORDER BY p.paid_on DESC, p.created_at DESC, p.id DESC
      LIMIT 8
    `,
    prisma.$queryRaw`
      WITH selected AS (
        SELECT a.id, a.student_id, a.class_id, a.currency, a.snapshot->>'name' AS structure_name
        FROM fee_assignments a
        WHERE a.institution_id = ${institutionId}::uuid ${year} ${group}
      ), adjustments AS (
        SELECT x.installment_id, SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
        FROM fee_adjustments x JOIN fee_installments i ON i.id = x.installment_id
        JOIN selected a ON a.id = i.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), allocations AS (
        SELECT x.installment_id, SUM(x.amount_minor) AS paid
        FROM fee_payment_allocations x JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
        JOIN selected a ON a.id = x.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      )
      SELECT i.id AS "installmentId", a.id AS "assignmentId", a.student_id AS "studentId",
        st.full_name AS "studentName", sd.student_number AS "studentNumber",
        TRIM(CONCAT(c.name, CASE WHEN c.division IS NOT NULL AND c.division <> '' THEN ' ' || c.division ELSE '' END)) AS "className",
        a.structure_name AS "structureName", a.currency,
        i.label, i.due_on AS "dueOn",
        (i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0))::int AS "outstandingMinor"
      FROM fee_installments i
      JOIN selected a ON a.id = i.assignment_id
      JOIN profiles st ON st.id = a.student_id AND st.institution_id = ${institutionId}::uuid
      LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
      JOIN classes c ON c.id = a.class_id AND c.institution_id = ${institutionId}::uuid
      LEFT JOIN adjustments ad ON ad.installment_id = i.id
      LEFT JOIN allocations al ON al.installment_id = i.id
      WHERE (i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)) > 0
        AND i.due_on >= (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
      ORDER BY i.due_on ASC, st.full_name ASC
      LIMIT 8
    `,
    prisma.$queryRaw`
      WITH selected AS (
        SELECT a.id, a.student_id, a.class_id, a.currency, a.snapshot->>'name' AS structure_name
        FROM fee_assignments a
        WHERE a.institution_id = ${institutionId}::uuid ${year} ${group}
      ), adjustments AS (
        SELECT x.installment_id, SUM(CASE WHEN x.kind = 'CHARGE' THEN x.amount_minor ELSE -x.amount_minor END) AS net
        FROM fee_adjustments x JOIN fee_installments i ON i.id = x.installment_id
        JOIN selected a ON a.id = i.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), allocations AS (
        SELECT x.installment_id, SUM(x.amount_minor) AS paid
        FROM fee_payment_allocations x JOIN fee_payments p ON p.id = x.payment_id AND p.status = 'CONFIRMED'
        JOIN selected a ON a.id = x.assignment_id
        WHERE x.institution_id = ${institutionId}::uuid GROUP BY x.installment_id
      ), per_assignment AS (
        SELECT a.id AS "assignmentId", a.student_id AS "studentId", a.class_id, a.currency, a.structure_name,
          SUM(i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)) AS outstanding,
          SUM(CASE WHEN i.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
            THEN i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0) ELSE 0 END) AS overdue,
          MIN(CASE WHEN i.due_on < (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Kolkata')::date
            AND (i.original_minor + COALESCE(ad.net, 0) - COALESCE(al.paid, 0)) > 0
            THEN i.due_on END) AS "earliestOverdueOn"
        FROM selected a
        JOIN fee_installments i ON i.assignment_id = a.id
        LEFT JOIN adjustments ad ON ad.installment_id = i.id
        LEFT JOIN allocations al ON al.installment_id = i.id
        GROUP BY a.id, a.student_id, a.class_id, a.currency, a.structure_name
      )
      SELECT p."assignmentId", p."studentId", st.full_name AS "studentName",
        sd.student_number AS "studentNumber",
        TRIM(CONCAT(c.name, CASE WHEN c.division IS NOT NULL AND c.division <> '' THEN ' ' || c.division ELSE '' END)) AS "className",
        p.structure_name AS "structureName", p.currency,
        p.outstanding::text AS "outstandingMinor", p.overdue::text AS "overdueMinor",
        p."earliestOverdueOn"
      FROM per_assignment p
      JOIN profiles st ON st.id = p."studentId" AND st.institution_id = ${institutionId}::uuid
      LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
      JOIN classes c ON c.id = p.class_id AND c.institution_id = ${institutionId}::uuid
      WHERE p.overdue > 0
      ORDER BY p.overdue DESC, p."earliestOverdueOn" ASC
      LIMIT 8
    `,
    prisma.$queryRaw`
      SELECT p.id, p.assignment_id AS "assignmentId", p.amount_minor AS "amountMinor",
        p.paid_on AS "paidOn", p.method, p.reference, p.created_at AS "createdAt",
        st.full_name AS "studentName", sd.student_number AS "studentNumber",
        TRIM(CONCAT(c.name, CASE WHEN c.division IS NOT NULL AND c.division <> '' THEN ' ' || c.division ELSE '' END)) AS "className",
        a.snapshot->>'name' AS "structureName", a.currency
      FROM fee_payments p
      JOIN fee_assignments a ON a.id = p.assignment_id AND a.institution_id = p.institution_id
      JOIN profiles st ON st.id = a.student_id AND st.institution_id = a.institution_id
      LEFT JOIN student_details sd ON sd.profile_id = st.id AND sd.institution_id = st.institution_id
      JOIN classes c ON c.id = a.class_id AND c.institution_id = a.institution_id
      WHERE p.institution_id = ${institutionId}::uuid
        AND p.status = 'PENDING_CLEARANCE'
        ${paymentYearFilter} ${paymentClassFilter}
      ORDER BY p.paid_on ASC, p.created_at ASC
      LIMIT 10
    `,
  ]);

  return {
    ...summaryRow,
    pendingClearanceMinor: toNum(clearanceRow?.pendingClearanceMinor),
    pendingClearanceCount: toNum(clearanceRow?.pendingClearanceCount),
    totalStudents: toNum(summaryRow?.totalStudents),
    availableAcademicYears: yearRows.map((r) => r.academicYear),
    classBreakdown: classRows.map((r) => ({
      classId: r.classId,
      className: r.className,
      academicYear: r.academicYear,
      studentCount: toNum(r.studentCount),
      assignedMinor: toNum(r.assignedMinor),
      payableMinor: toNum(r.payableMinor),
      paidMinor: toNum(r.paidMinor),
      outstandingMinor: toNum(r.outstandingMinor),
      overdueMinor: toNum(r.overdueMinor),
    })),
    monthlyCollections: monthlyRows.map((r) => ({
      month: r.month,
      collectedMinor: toNum(r.collectedMinor),
      paymentCount: toNum(r.paymentCount),
    })),
    recentPayments: recentPaymentRows,
    upcomingInstallments: upcomingInstallmentRows,
    overdueStudents: overdueStudentRows.map((r) => ({
      ...r,
      outstandingMinor: toNum(r.outstandingMinor),
      overdueMinor: toNum(r.overdueMinor),
    })),
    pendingClearances: pendingClearanceRows,
  };
}
