import prisma from "../../config/prisma.js";
import { Prisma } from "@prisma/client";

export async function feeDashboard({ institutionId }, { academicYear, classId }) {
  const year = academicYear ? Prisma.sql`AND a.academic_year = ${academicYear}` : Prisma.empty;
  const group = classId ? Prisma.sql`AND a.class_id = ${classId}::uuid` : Prisma.empty;
  const [row] = await prisma.$queryRaw`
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
      COUNT(*) FILTER (WHERE payable > 0 AND paid = 0)::text AS "unpaidStudents"
    FROM student
  `;
  return row;
}
