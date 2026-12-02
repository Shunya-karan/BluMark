import { describe, expect, it, vi } from "vitest";
import validate from "../src/middleware/validate.js";
import {
  bulkManualAttendanceSchema,
  bulkUpdateAttendanceSchema,
} from "../src/modules/teachers/teacher.validation.js";

describe("bulk attendance validation", () => {
  it.each([
    [bulkManualAttendanceSchema, "studentId"],
    [bulkUpdateAttendanceSchema, "recordId"],
  ])("rejects duplicates and unexpected fields for %s", (schema, idField) => {
    const record = {
      [idField]: "10000000-0000-4000-8000-000000000001",
      status: "PRESENT",
    };
    for (const body of [
      { records: [record, record] },
      { records: [record], institutionId: "unexpected" },
      { records: [{ ...record, status: "INVALID" }] },
    ]) {
      const next = vi.fn();
      validate(schema)({ body }, {}, next);
      expect(next.mock.calls[0][0]).toMatchObject({ statusCode: 400 });
    }
    expect(schema.safeParse({ records: [record] }).success).toBe(true);
  });
});
