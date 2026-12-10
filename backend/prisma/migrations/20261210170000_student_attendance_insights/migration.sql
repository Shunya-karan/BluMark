ALTER TABLE "institutions"
  ADD COLUMN "attendance_target_percent" DECIMAL(5,2) CHECK ("attendance_target_percent" BETWEEN 0.01 AND 100),
  ADD COLUMN "attendance_critical_gap" DECIMAL(5,2) CHECK ("attendance_critical_gap" BETWEEN 0.01 AND 100),
  ADD COLUMN "attendance_warning_misses" INTEGER CHECK ("attendance_warning_misses" BETWEEN 1 AND 100);

ALTER TABLE "subjects"
  ADD COLUMN "attendance_target_percent" DECIMAL(5,2) CHECK ("attendance_target_percent" BETWEEN 0.01 AND 100);

ALTER TABLE "timetable_slots"
  ADD COLUMN "attendance_kind" VARCHAR(10) CHECK ("attendance_kind" IN ('LECTURE','PRACTICAL'));

CREATE TABLE "attendance_risk_states" (
  "institution_id" UUID NOT NULL,
  "student_id" UUID NOT NULL,
  "subject_id" UUID NOT NULL,
  "risk" VARCHAR(24) NOT NULL,
  "observed_at" TIMESTAMPTZ(3) NOT NULL,
  PRIMARY KEY ("institution_id", "student_id", "subject_id"),
  FOREIGN KEY ("student_id", "institution_id") REFERENCES "profiles" ("id", "institution_id") ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY ("subject_id", "institution_id") REFERENCES "subjects" ("id", "institution_id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "attendance_risk_states_subject_id_institution_id_idx" ON "attendance_risk_states" ("subject_id", "institution_id");
