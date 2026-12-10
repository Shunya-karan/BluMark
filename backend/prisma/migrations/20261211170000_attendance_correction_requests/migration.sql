ALTER TABLE "institutions"
  ADD COLUMN "attendance_correction_days" INTEGER CHECK ("attendance_correction_days" BETWEEN 1 AND 90),
  ADD COLUMN "attendance_correction_allow_expired" BOOLEAN;

CREATE UNIQUE INDEX "attendance_records_id_institution_id_key" ON "attendance_records"("id", "institution_id");
CREATE TYPE "attendance_correction_status" AS ENUM ('PENDING', 'APPROVED', 'REJECTED', 'CANCELLED');
CREATE TABLE "attendance_correction_requests" (
  "id" UUID NOT NULL PRIMARY KEY,
  "institution_id" UUID NOT NULL,
  "student_id" UUID NOT NULL,
  "session_id" UUID NOT NULL,
  "attendance_record_id" UUID,
  "original_status" "attendance_status",
  "original_record_updated_at" TIMESTAMPTZ(3),
  "requested_status" "attendance_status" NOT NULL,
  "reason" TEXT NOT NULL CHECK(char_length("reason") BETWEEN 15 AND 1000),
  "status" "attendance_correction_status" NOT NULL DEFAULT 'PENDING',
  "reviewed_by" UUID,
  "reviewer_remarks" TEXT,
  "reviewed_at" TIMESTAMPTZ(3),
  "cancelled_at" TIMESTAMPTZ(3),
  "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ(3) NOT NULL,
  CONSTRAINT "attendance_correction_requests_student_id_institution_id_fkey" FOREIGN KEY ("student_id", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "attendance_correction_requests_reviewed_by_institution_id_fkey" FOREIGN KEY ("reviewed_by", "institution_id") REFERENCES "profiles"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "attendance_correction_requests_session_id_institution_id_fkey" FOREIGN KEY ("session_id", "institution_id") REFERENCES "attendance_sessions"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "attendance_correction_requests_attendance_record_id_instit_fkey" FOREIGN KEY ("attendance_record_id", "institution_id") REFERENCES "attendance_records"("id", "institution_id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "attendance_correction_requests_institution_id_student_id_se_key" ON "attendance_correction_requests"("institution_id", "student_id", "session_id");
CREATE INDEX "attendance_correction_requests_institution_id_student_id_st_idx" ON "attendance_correction_requests"("institution_id", "student_id", "status", "created_at");
CREATE INDEX "attendance_correction_requests_institution_id_session_id_st_idx" ON "attendance_correction_requests"("institution_id", "session_id", "status", "created_at");

ALTER TABLE "notifications" ADD COLUMN "attendance_correction_request_id" UUID;
