import ExcelJS from "@ayocore/exceljs";
import PDFDocument from "pdfkit";
import { pipeline } from "node:stream/promises";
import prisma from "../../config/prisma.js";
import AppError from "../../utils/AppError.js";

const day = value => value.toISOString().slice(0, 10);
const money = amount => "INR " + (amount / 100).toFixed(2);
const columns = ["Payment date", "Student", "Class", "Year", "Method", "Status", "Amount", "Receipt"];

export async function feeCollectionReport({ institutionId }, query) {
  const { from, to, academicYear, classId, studentId, method, status } = query;
  const payments = await prisma.feePayment.findMany({
    where: { institutionId, ...(status && { status }), ...(method && { method }),
      paidOn: { gte: new Date(from), lte: new Date(to) },
      assignment: { institutionId, ...(academicYear && { academicYear }), ...(classId && { classId }), ...(studentId && { studentId }) },
    },
    select: {
      paidOn: true, method: true, status: true, amountMinor: true, receiptNumber: true,
      assignment: { select: { academicYear: true, enrollment: { select: {
        schoolClass: { select: { name: true, division: true } },
        student: { select: { fullName: true } },
      } } } },
    },
    orderBy: [{ paidOn: "asc" }, { id: "asc" }],
    take: 2001,
  });
  if (payments.length > 2000) throw new AppError("Choose a shorter period or a narrower class or student filter", 422);
  const report = { from, to, grossMinor: 0, reversalMinor: 0, netMinor: 0, rows: [] };
  for (const row of payments) {
    if (row.receiptNumber) {
      report.grossMinor += row.amountMinor;
      if (row.status === "REVERSED") report.reversalMinor += row.amountMinor;
    }
    report.rows.push([day(row.paidOn), row.assignment.enrollment.student.fullName,
      [row.assignment.enrollment.schoolClass.name, row.assignment.enrollment.schoolClass.division].filter(Boolean).join(" "),
      row.assignment.academicYear, row.method, row.status, row.amountMinor, row.receiptNumber ?? ""]);
  }
  report.netMinor = report.grossMinor - report.reversalMinor;
  return report;
}

export async function exportCollections(report, format, output) {
  if (format === "xlsx") {
    const workbook = new ExcelJS.Workbook();
    const overview = workbook.addWorksheet("Summary");
    overview.columns = [{ width: 24 }, { width: 25 }];
    overview.addRows([["Period", report.from + " to " + report.to], ["Gross (INR)", report.grossMinor / 100],
      ["Reversals (INR)", report.reversalMinor / 100], ["Net (INR)", report.netMinor / 100]]);
    overview.getColumn(2).numFmt = "#,##0.00";
    const sheet = workbook.addWorksheet("Collections", { views: [{ state: "frozen", ySplit: 1 }] });
    sheet.columns = columns.map((header, index) => ({ header, width: [17, 30, 30, 17, 20, 24, 16, 42][index] }));
    sheet.getRow(1).font = { bold: true, color: { argb: "FFFFFFFF" } };
    sheet.getRow(1).fill = { type: "pattern", pattern: "solid", fgColor: { argb: "FF086C70" } };
    sheet.getColumn(7).numFmt = "#,##0.00";
    for (const row of report.rows) sheet.addRow(row.map((cell, index) => index === 6 ? cell / 100 : cell));
    sheet.autoFilter = { from: "A1", to: "H" + (report.rows.length + 1) };
    await workbook.xlsx.write(output);
    output.end();
    return;
  }

  const doc = new PDFDocument({ layout: "landscape", size: "A4", margin: 42, autoFirstPage: false });
  const transfer = pipeline(doc, output);
  const widths = [64, 135, 128, 54, 68, 70, 76, 130];
  let y, page = 0;
  const print = (cells, textY) => {
    let x = 42;
    cells.forEach((cell, index) => {
      doc.text(String(cell), x, textY, { width: widths[index] - 7 });
      x += widths[index];
    });
  };
  const header = () => {
    doc.addPage();
    doc.font("Helvetica-Bold").fontSize(18).fillColor("#086C70").text("BluMark | Fee collections");
    doc.font("Helvetica").fontSize(10).fillColor("#102A43").text(report.from + " to " + report.to +
      " · Gross " + money(report.grossMinor) + " · Reversed " + money(report.reversalMinor) + " · Net " + money(report.netMinor));
    doc.text("Page " + ++page, 42, 540);
    doc.font("Helvetica-Bold").fontSize(9);
    print(columns, 103);
    y = 126;
  };
  header();
  if (!report.rows.length) doc.font("Helvetica").fontSize(10).text("No payment records match this report.", 42, y);
  for (const record of report.rows) {
    const cells = record.map((value, index) => index === 6 ? money(value) : value);
    doc.font("Helvetica").fontSize(8);
    const height = Math.max(20, ...cells.map((cell, index) =>
      doc.heightOfString(String(cell), { width: widths[index] - 7 }) + 6));
    if (y + height > 524) {
      header();
      doc.font("Helvetica").fontSize(8);
    }
    print(cells, y);
    y += height;
  }
  doc.end();
  await transfer;
}
