import { PassThrough } from "node:stream";
import ExcelJS from "@ayocore/exceljs";
import { describe, expect, it, vi } from "vitest";
import { sampleReport } from "./report-example.fixture.js";
import { reportTables, writePdf, writeXlsx } from "../src/modules/teachers/teacher.report-files.js";
import { buildReport, reportQuery } from "../src/modules/teachers/teacher.reports.js";

async function bytes(write, report) {
  const output = new PassThrough();
  const chunks = [];
  output.on("data", chunk => chunks.push(chunk));
  await write(report, output);
  return Buffer.concat(chunks);
}

describe("teacher attendance report files", () => {
  it("writes real Excel sheets, rates and string cells without interpreting formulas", async () => {
    const report = sampleReport(5);
    report.rows[0].name = '=HYPERLINK("https://example.com","Click")';
    const workbook = new ExcelJS.Workbook();
    await workbook.xlsx.load(await bytes(writeXlsx, report));
    expect(workbook.worksheets.map(s => s.name)).toEqual(["Report", "Summary", "Attendance details", "Defaulters"]);
    const summary = workbook.getWorksheet("Summary");
    expect(summary.getCell("B2").value).toBe(report.rows[0].name);
    expect(summary.getCell("B2").formula).toBeUndefined();
    expect(summary.getCell("G3").value).toBe(1);
    expect(summary.getCell("H3").value).toBe(0.8);
    expect(summary.getCell("H3").numFmt).toBe("0.00%");
    expect(workbook.getWorksheet("Attendance details").getCell("E2").value).toBe("UNMARKED");
  });

  it("produces PDF pages for long names, a large class and an empty result", async () => {
    for (const size of [0, 250]) {
      const buffer = await bytes(writePdf, sampleReport(size));
      const pdf = buffer.toString("latin1");
      expect(pdf.startsWith("%PDF-")).toBe(true);
      expect(pdf.trimEnd().endsWith("%%EOF")).toBe(true);
      expect((pdf.match(/\/Type \/Page\b/g) ?? []).length).toBeGreaterThanOrEqual(size ? 8 : 2);
    }
  });

  it("applies the recorded mark filter without changing attendance denominators", () => {
    const report = { ...sampleReport(2), status: "UNMARKED" };
    expect(reportTables(report)[1][2]).toHaveLength(1);
    expect(reportTables(report)[0][2]).toHaveLength(2);
  });

  it("checks teacher and institution ownership before reading report data", async () => {
    const db = { classSubject: { findFirst: vi.fn().mockResolvedValue(null) } };
    await expect(buildReport({ id: "teacher", institutionId: "tenant" },
      { assignmentId: "outside" }, db)).rejects.toMatchObject({ statusCode: 404 });
    expect(db.classSubject.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: "outside", teacherId: "teacher", institutionId: "tenant" },
    }));
  });

  it("rejects out-of-range, incompatible and client-supplied scope parameters", () => {
    const valid = { assignmentId: "11111111-1111-4111-8111-111111111111", type: "daily", from: "2026-01-01", to: "2026-01-01" };
    expect(reportQuery.safeParse(valid).success).toBe(true);
    const individual = { ...valid, type: "student" };
    const studentId = "22222222-2222-4222-8222-222222222222";
    expect(reportQuery.safeParse(individual).success).toBe(false);
    expect(reportQuery.safeParse({ ...individual, studentId }).success).toBe(true);
    for (const input of [
      { to: "2026-01-02" }, { type: "session" }, { type: "lecture", kind: "PRACTICAL" },
      { institutionId: "another" }, { from: "2024-01-01", type: "custom" },
    ]) expect(reportQuery.safeParse({ ...valid, ...input }).success).toBe(false);
  });
});
