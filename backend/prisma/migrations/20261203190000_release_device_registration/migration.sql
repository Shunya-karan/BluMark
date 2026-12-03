ALTER TYPE "device_status" ADD VALUE 'RELEASED';
ALTER TABLE "devices"
  ADD COLUMN "released_identifier" TEXT,
  ALTER COLUMN "device_identifier" DROP NOT NULL,
  ADD CONSTRAINT "devices_identifier_matches_status" CHECK (
    CASE WHEN status::text = 'RELEASED'
      THEN device_identifier IS NULL AND released_identifier IS NOT NULL
      ELSE device_identifier IS NOT NULL AND released_identifier IS NULL
    END
  );
