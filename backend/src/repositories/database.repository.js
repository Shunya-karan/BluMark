import prisma from "../config/prisma.js";

export async function checkDatabaseConnection() {
  await prisma.$queryRaw`select 1`;
}

export async function checkApplicationSchema() {
  // PostgreSQL resolves these references without scanning application data.
  await prisma.$queryRaw`
    SELECT 1 FROM institutions WHERE FALSE AND (
      attendance_target_percent IS NULL OR attendance_critical_gap IS NULL OR
      attendance_warning_misses IS NULL OR attendance_correction_days IS NULL OR
      attendance_correction_allow_expired IS NULL)
    UNION ALL SELECT 1 FROM subjects WHERE FALSE AND attendance_target_percent IS NULL
    UNION ALL SELECT 1 FROM timetable_slots WHERE FALSE AND attendance_kind IS NULL
    UNION ALL SELECT 1 FROM attendance_risk_states WHERE FALSE AND observed_at IS NULL
    UNION ALL SELECT 1 FROM attendance_correction_requests WHERE FALSE AND status IS NULL
    UNION ALL SELECT 1 FROM notifications WHERE FALSE AND attendance_correction_request_id IS NULL
    UNION ALL SELECT 1 FROM fee_categories WHERE FALSE
    UNION ALL SELECT 1 FROM fee_structures WHERE FALSE
    UNION ALL SELECT 1 FROM fee_structure_items WHERE FALSE
    UNION ALL SELECT 1 FROM fee_schedule_entries WHERE FALSE
    UNION ALL SELECT 1 FROM fee_assignments WHERE FALSE
    UNION ALL SELECT 1 FROM fee_installments WHERE FALSE
    UNION ALL SELECT 1 FROM fee_payments WHERE FALSE AND receipt_snapshot IS NULL
    UNION ALL SELECT 1 FROM fee_payment_allocations WHERE FALSE
    UNION ALL SELECT 1 FROM fee_adjustments WHERE FALSE
    UNION ALL SELECT 1 FROM fee_payment_reversals WHERE FALSE
  `;
}

export function disconnectDatabase() {
  return prisma.$disconnect();
}
