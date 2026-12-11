BEGIN;

-- CreateEnum
CREATE TYPE "fee_structure_status" AS ENUM ('DRAFT', 'PUBLISHED', 'ARCHIVED');

-- CreateEnum
CREATE TYPE "fee_payment_status" AS ENUM ('PENDING_CLEARANCE', 'CONFIRMED', 'REVERSED');

-- CreateEnum
CREATE TYPE "fee_payment_method" AS ENUM ('CASH', 'UPI', 'BANK_TRANSFER', 'CHEQUE', 'DEMAND_DRAFT', 'OTHER');

-- CreateEnum
CREATE TYPE "fee_adjustment_kind" AS ENUM ('SCHOLARSHIP', 'DISCOUNT', 'CONCESSION', 'WAIVER', 'CHARGE');

-- CreateTable
CREATE TABLE "fee_categories" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "code" VARCHAR(40) NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "fee_categories_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_structures" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "class_id" UUID NOT NULL,
    "academic_year" VARCHAR(50) NOT NULL,
    "name" VARCHAR(120) NOT NULL,
    "description" VARCHAR(1000),
    "currency" CHAR(3) NOT NULL DEFAULT 'INR',
    "effective_on" DATE NOT NULL,
    "status" "fee_structure_status" NOT NULL DEFAULT 'DRAFT',
    "created_by" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT "fee_structures_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_structure_items" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "structure_id" UUID NOT NULL,
    "category_id" UUID NOT NULL,
    "label" VARCHAR(160) NOT NULL,
    "amount_minor" INTEGER NOT NULL,
    "mandatory" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "fee_structure_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_schedule_entries" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "structure_id" UUID NOT NULL,
    "position" INTEGER NOT NULL,
    "label" VARCHAR(120) NOT NULL,
    "due_on" DATE NOT NULL,
    "amount_minor" INTEGER NOT NULL,

    CONSTRAINT "fee_schedule_entries_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_assignments" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "class_id" UUID NOT NULL,
    "student_id" UUID NOT NULL,
    "structure_id" UUID NOT NULL,
    "academic_year" VARCHAR(50) NOT NULL,
    "currency" CHAR(3) NOT NULL,
    "original_minor" INTEGER NOT NULL,
    "snapshot" JSONB NOT NULL,
    "assigned_by" UUID NOT NULL,
    "assigned_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "fee_assignments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_installments" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "assignment_id" UUID NOT NULL,
    "position" INTEGER NOT NULL,
    "label" VARCHAR(120) NOT NULL,
    "due_on" DATE NOT NULL,
    "original_minor" INTEGER NOT NULL,

    CONSTRAINT "fee_installments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_payments" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "assignment_id" UUID NOT NULL,
    "idempotency_key" UUID NOT NULL,
    "request_digest" CHAR(64) NOT NULL,
    "amount_minor" INTEGER NOT NULL,
    "paid_on" DATE NOT NULL,
    "method" "fee_payment_method" NOT NULL,
    "reference" VARCHAR(100),
    "remarks" VARCHAR(500),
    "receipt_number" VARCHAR(64),
    "receipt_snapshot" JSONB,
    "status" "fee_payment_status" NOT NULL,
    "recorded_by" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "fee_payments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_payment_allocations" (
    "institution_id" UUID NOT NULL,
    "assignment_id" UUID NOT NULL,
    "payment_id" UUID NOT NULL,
    "installment_id" UUID NOT NULL,
    "amount_minor" INTEGER NOT NULL,

    CONSTRAINT "fee_payment_allocations_pkey" PRIMARY KEY ("payment_id","installment_id")
);

-- CreateTable
CREATE TABLE "fee_adjustments" (
    "id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "installment_id" UUID NOT NULL,
    "kind" "fee_adjustment_kind" NOT NULL,
    "amount_minor" INTEGER NOT NULL,
    "reason" VARCHAR(500) NOT NULL,
    "approved_by" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "fee_adjustments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "fee_payment_reversals" (
    "payment_id" UUID NOT NULL,
    "institution_id" UUID NOT NULL,
    "reversed_by" UUID NOT NULL,
    "reason" VARCHAR(500) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "fee_payment_reversals_pkey" PRIMARY KEY ("payment_id")
);

-- CreateIndex
CREATE UNIQUE INDEX "fee_categories_id_institution_id_key" ON "fee_categories"("id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_categories_institution_id_code_key" ON "fee_categories"("institution_id", "code");

-- CreateIndex
CREATE INDEX "fee_structures_institution_id_academic_year_class_id_status_idx" ON "fee_structures"("institution_id", "academic_year", "class_id", "status");

-- CreateIndex
CREATE UNIQUE INDEX "fee_structures_id_institution_id_key" ON "fee_structures"("id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_structures_id_institution_id_class_id_key" ON "fee_structures"("id", "institution_id", "class_id");

-- CreateIndex
CREATE INDEX "fee_structure_items_structure_id_institution_id_idx" ON "fee_structure_items"("structure_id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_schedule_entries_structure_id_position_key" ON "fee_schedule_entries"("structure_id", "position");

-- CreateIndex
CREATE INDEX "fee_assignments_institution_id_student_id_academic_year_idx" ON "fee_assignments"("institution_id", "student_id", "academic_year");

-- CreateIndex
CREATE INDEX "fee_assignments_institution_id_class_id_academic_year_idx" ON "fee_assignments"("institution_id", "class_id", "academic_year");

-- CreateIndex
CREATE UNIQUE INDEX "fee_assignments_id_institution_id_key" ON "fee_assignments"("id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_assignments_structure_id_student_id_key" ON "fee_assignments"("structure_id", "student_id");

-- CreateIndex
CREATE INDEX "fee_installments_institution_id_due_on_idx" ON "fee_installments"("institution_id", "due_on");

-- CreateIndex
CREATE UNIQUE INDEX "fee_installments_id_institution_id_key" ON "fee_installments"("id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_installments_id_institution_id_assignment_id_key" ON "fee_installments"("id", "institution_id", "assignment_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_installments_assignment_id_position_key" ON "fee_installments"("assignment_id", "position");

-- CreateIndex
CREATE INDEX "fee_payments_institution_id_paid_on_idx" ON "fee_payments"("institution_id", "paid_on");

-- CreateIndex
CREATE INDEX "fee_payments_assignment_id_institution_id_status_idx" ON "fee_payments"("assignment_id", "institution_id", "status");

-- CreateIndex
CREATE UNIQUE INDEX "fee_payments_id_institution_id_key" ON "fee_payments"("id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_payments_id_institution_id_assignment_id_key" ON "fee_payments"("id", "institution_id", "assignment_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_payments_institution_id_idempotency_key_key" ON "fee_payments"("institution_id", "idempotency_key");

-- CreateIndex
CREATE UNIQUE INDEX "fee_payments_institution_id_receipt_number_key" ON "fee_payments"("institution_id", "receipt_number");

-- CreateIndex
CREATE INDEX "fee_payment_allocations_installment_id_institution_id_idx" ON "fee_payment_allocations"("installment_id", "institution_id");

-- CreateIndex
CREATE INDEX "fee_adjustments_installment_id_institution_id_idx" ON "fee_adjustments"("installment_id", "institution_id");

-- CreateIndex
CREATE UNIQUE INDEX "fee_payment_reversals_payment_id_institution_id_key" ON "fee_payment_reversals"("payment_id", "institution_id");

-- AddForeignKey
ALTER TABLE "fee_categories" ADD CONSTRAINT "fee_categories_institution_id_fkey" FOREIGN KEY ("institution_id") REFERENCES "institutions"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_structures" ADD CONSTRAINT "fee_structures_class_id_institution_id_fkey" FOREIGN KEY ("class_id", "institution_id") REFERENCES "classes"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_structures" ADD CONSTRAINT "fee_structures_created_by_institution_id_fkey" FOREIGN KEY ("created_by", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_structure_items" ADD CONSTRAINT "fee_structure_items_structure_id_institution_id_fkey" FOREIGN KEY ("structure_id", "institution_id") REFERENCES "fee_structures"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_structure_items" ADD CONSTRAINT "fee_structure_items_category_id_institution_id_fkey" FOREIGN KEY ("category_id", "institution_id") REFERENCES "fee_categories"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_schedule_entries" ADD CONSTRAINT "fee_schedule_entries_structure_id_institution_id_fkey" FOREIGN KEY ("structure_id", "institution_id") REFERENCES "fee_structures"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_assignments" ADD CONSTRAINT "fee_assignments_structure_id_institution_id_class_id_fkey" FOREIGN KEY ("structure_id", "institution_id", "class_id") REFERENCES "fee_structures"("id", "institution_id", "class_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_assignments" ADD CONSTRAINT "fee_assignments_student_id_class_id_fkey" FOREIGN KEY ("student_id", "class_id") REFERENCES "enrollments"("student_id", "class_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_assignments" ADD CONSTRAINT "fee_assignments_assigned_by_institution_id_fkey" FOREIGN KEY ("assigned_by", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_installments" ADD CONSTRAINT "fee_installments_assignment_id_institution_id_fkey" FOREIGN KEY ("assignment_id", "institution_id") REFERENCES "fee_assignments"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_payments" ADD CONSTRAINT "fee_payments_assignment_id_institution_id_fkey" FOREIGN KEY ("assignment_id", "institution_id") REFERENCES "fee_assignments"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_payments" ADD CONSTRAINT "fee_payments_recorded_by_institution_id_fkey" FOREIGN KEY ("recorded_by", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_payment_allocations" ADD CONSTRAINT "fee_payment_allocations_payment_id_institution_id_assignme_fkey" FOREIGN KEY ("payment_id", "institution_id", "assignment_id") REFERENCES "fee_payments"("id", "institution_id", "assignment_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_payment_allocations" ADD CONSTRAINT "fee_payment_allocations_installment_id_institution_id_assi_fkey" FOREIGN KEY ("installment_id", "institution_id", "assignment_id") REFERENCES "fee_installments"("id", "institution_id", "assignment_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_adjustments" ADD CONSTRAINT "fee_adjustments_installment_id_institution_id_fkey" FOREIGN KEY ("installment_id", "institution_id") REFERENCES "fee_installments"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_adjustments" ADD CONSTRAINT "fee_adjustments_approved_by_institution_id_fkey" FOREIGN KEY ("approved_by", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_payment_reversals" ADD CONSTRAINT "fee_payment_reversals_payment_id_institution_id_fkey" FOREIGN KEY ("payment_id", "institution_id") REFERENCES "fee_payments"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "fee_payment_reversals" ADD CONSTRAINT "fee_payment_reversals_reversed_by_institution_id_fkey" FOREIGN KEY ("reversed_by", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE;


-- Monetary columns are denominated in integer minor units.
ALTER TABLE "fee_structure_items" ADD CHECK ("amount_minor" > 0);
ALTER TABLE "fee_schedule_entries" ADD CHECK ("amount_minor" > 0 AND "position" > 0);
ALTER TABLE "fee_assignments" ADD CHECK ("original_minor" > 0);
ALTER TABLE "fee_installments" ADD CHECK ("original_minor" > 0 AND "position" > 0);
ALTER TABLE "fee_payments" ADD CHECK ("amount_minor" > 0);
ALTER TABLE "fee_payment_allocations" ADD CHECK ("amount_minor" > 0);
ALTER TABLE "fee_adjustments" ADD CHECK ("amount_minor" > 0);

CREATE UNIQUE INDEX "fee_payments_active_reference_unique"
ON "fee_payments" ("institution_id", "method", "reference")
WHERE "reference" IS NOT NULL AND "status" <> 'REVERSED';

COMMIT;
