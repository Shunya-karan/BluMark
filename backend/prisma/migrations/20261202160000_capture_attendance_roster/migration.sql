-- Existing sessions have no reliable historical roster. Only new sessions capture one.
ALTER TABLE "attendance_sessions" ADD COLUMN "roster_captured" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "attendance_sessions" ALTER COLUMN "roster_captured" SET DEFAULT true;

ALTER TYPE "attendance_method" ADD VALUE 'AUTOMATIC';

CREATE TABLE "attendance_session_students" (
    "institution_id" UUID NOT NULL,
    "session_id" UUID NOT NULL,
    "student_id" UUID NOT NULL,
    CONSTRAINT "attendance_session_students_pkey" PRIMARY KEY ("session_id", "student_id"),
    CONSTRAINT "attendance_session_students_session_id_institution_id_fkey"
        FOREIGN KEY ("session_id", "institution_id") REFERENCES "attendance_sessions" ("id", "institution_id")
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT "attendance_session_students_student_id_institution_id_fkey"
        FOREIGN KEY ("student_id", "institution_id") REFERENCES "profiles" ("id", "institution_id")
        ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX "attendance_session_students_student_id_institution_id_idx"
    ON "attendance_session_students" ("student_id", "institution_id");

CREATE FUNCTION capture_attendance_session_roster() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO attendance_session_students (institution_id, session_id, student_id)
    SELECT NEW.institution_id, NEW.id, enrollment.student_id
    FROM class_subjects AS assignment
    JOIN enrollments AS enrollment
      ON enrollment.class_id = assignment.class_id AND enrollment.institution_id = assignment.institution_id
    JOIN profiles AS student
      ON student.id = enrollment.student_id AND student.institution_id = enrollment.institution_id
    WHERE assignment.id = NEW.class_subject_id
      AND assignment.institution_id = NEW.institution_id
      AND enrollment.is_active
      AND student.is_active
      AND student.role = 'STUDENT';

    RETURN NEW;
END;
$$;

CREATE TRIGGER capture_attendance_session_roster
AFTER INSERT ON attendance_sessions
FOR EACH ROW WHEN (NEW.roster_captured)
EXECUTE FUNCTION capture_attendance_session_roster();

CREATE FUNCTION finalize_attendance_session_absences() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO attendance_records (id, institution_id, session_id, student_id, status, method, marked_at, updated_at)
    SELECT gen_random_uuid(), roster.institution_id, roster.session_id, roster.student_id,
           'ABSENT', 'AUTOMATIC', COALESCE(NEW.ended_at, CURRENT_TIMESTAMP), CURRENT_TIMESTAMP
    FROM attendance_session_students AS roster
    WHERE roster.session_id = NEW.id AND roster.institution_id = NEW.institution_id
    ON CONFLICT (session_id, student_id) DO NOTHING;

    RETURN NEW;
END;
$$;

CREATE TRIGGER finalize_attendance_session_absences
AFTER UPDATE OF status ON attendance_sessions
FOR EACH ROW WHEN (
    NEW.roster_captured AND OLD.status = 'ACTIVE' AND NEW.status IN ('COMPLETED', 'EXPIRED')
)
EXECUTE FUNCTION finalize_attendance_session_absences();
