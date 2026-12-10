import ExcelJS from "@ayocore/exceljs";
import PDFDocument from "pdfkit";

const teal = "0F766E";
const formatDate = value => new Date(value).toISOString().slice(0, 10);
const riskLabels = { CRITICAL: "Critical", AT_RISK: "Below target", WARNING: "Warning", ON_TRACK: "On track", INSUFFICIENT_DATA: "Insufficient data" };
const percent = value => value == null ? "—" : Number(value).toFixed(2) + "%";

export function reportTables(report) {
  const summary = row => [row.rollNumber ?? "", row.name, row.total, row.present,
    row.attended, row.missed, row.attendancePercentage == null ? null : row.attendancePercentage / 100,
    row.targetPercent / 100, riskLabels[row.risk],
    row.history.filter(item => item.recordedStatus === "ABSENT").length,
    row.history.filter(item => item.recordedStatus === "UNMARKED").length];
  const details = report.rows.flatMap(row => row.history.filter(item =>
    !report.status || report.status === item.recordedStatus).map(item =>
    [row.rollNumber ?? "", row.name, new Date(item.startsAt).toISOString().slice(0, 16).replace("T", " "), item.kind, item.recordedStatus, item.status]));
  const detail = ["Attendance details", ["Roll no.", "Student", "Session time (UTC)", "Type", "Recorded", "Counted as"], details];
  if (report.corrections) return [["Corrections", ["Roll no.", "Student", "Session date (UTC)", "Original", "Requested", "Decision", "Submitted (UTC)", "Reviewed (UTC)"],
    report.corrections.map(row => [row.student.studentDetails?.studentNumber ?? "", row.student.fullName,
      formatDate(row.session.startsAt), row.originalStatus ?? "UNMARKED", row.requestedStatus,
      row.status, row.createdAt.toISOString(), row.reviewedAt?.toISOString() ?? ""])]];
  const columns = ["Roll no.", "Student", "Counted", "Present", "Attended", "Missed", "Attendance", "Target", "Risk", "Absent marks", "Unmarked"];
  return [["Summary", columns, report.rows.map(summary)], detail,
    ["Defaulters", columns, report.rows.filter(row => ["CRITICAL", "AT_RISK"].includes(row.risk)).map(summary)]];
}

function metadata(report) {
  return [
    ["Institution", report.institution], ["Teacher", report.teacher],
    ["Class", report.className], ["Subject", report.subjectName], ["Academic period", report.period],
    ["Date range (UTC)", report.from + " to " + report.to], ["Generated (UTC)", report.generatedAt.toISOString()],
    ["Attendance policy", report.policyText],
    ["Synchronization", "Only server-confirmed records are available. Pending phone submissions are not included."],
    ["Recorded status filter", report.status ?? "All"],
  ];
}

export async function writeXlsx(report, output) {
  const workbook = new ExcelJS.Workbook();
  workbook.creator = "BluMark";
  const info = workbook.addWorksheet("Report");
  info.columns = [{ width: 26 }, { width: 100 }];
  info.addRow([report.title]);
  info.getRow(1).font = { bold: true, color: { argb: "FF" + teal }, size: 18 };
  for (const item of metadata(report)) info.addRow(item);
  info.getColumn(2).alignment = { wrapText: true };
  info.getRow(9).height = 30;
  info.getRow(10).height = 30;
  for (const [name, headings, rows] of reportTables(report)) {
    const sheet = workbook.addWorksheet(name, { views: [{ state: "frozen", ySplit: 1 }] });
    sheet.columns = headings.map((heading, i) => ({ header: heading, width: i === 1 ? 44 : Math.max(15, heading.length + 4) }));
    sheet.autoFilter = { from: { row: 1, column: 1 }, to: { row: Math.max(1, rows.length + 1), column: headings.length } };
    const header = sheet.getRow(1);
    header.height = 23;
    header.font = { bold: true, color: { argb: "FFFFFFFF" } };
    header.fill = { type: "pattern", pattern: "solid", fgColor: { argb: "FF" + teal } };
    for (const values of rows) sheet.addRow(values); // String cells are never written as formulas or hyperlinks.
    if (headings.includes("Attendance")) {
      sheet.getColumn(7).numFmt = "0.00%";
      sheet.getColumn(8).numFmt = "0.00%";
      if (rows.length) sheet.addConditionalFormatting({ ref: "G2:G" + (rows.length + 1), rules: [{
        type: "expression", formulae: ['AND(ISNUMBER(G2),G2<H2)'],
        style: { fill: { type: "pattern", pattern: "solid", bgColor: { argb: "FFFFE4E6" } } },
      }] });
    }
  }
  await workbook.xlsx.write(output);
  output.end();
}

export function writePdf(report, output) {
  const doc = new PDFDocument({ size: "A4", layout: "landscape", margin: 38, autoFirstPage: false,
    info: { Title: report.title, Author: "BluMark" } });
  const finished = new Promise((resolve, reject) => {
    output.once("finish", resolve);
    output.once("error", reject);
    output.once("close", resolve);
    doc.once("error", reject);
  });
  doc.pipe(output);
  const m = 38;
  let y, page = 0, widths;
  const tables = reportTables(report);
  // The defaulter list is already the primary selection in a defaulter report.
  for (const [name, headings, rows] of tables.filter(([name]) => name !== "Defaulters")) {
    const pageHeader = () => {
      doc.addPage();
      page++;
      doc.font("Helvetica-Bold").fontSize(12).fillColor("#" + teal).text("BluMark", m, 30);
      doc.fontSize(16).fillColor("#0F172A").text(report.title + "  |  " + name, m, 50);
      doc.font("Helvetica").fontSize(9);
      y = 73;
      for (const [label, value] of metadata(report)) {
        doc.text(label + ": " + value, m, y, { width: doc.page.width - 2 * m });
        y = doc.y + 2;
      }
      doc.fontSize(8).text("Page " + page, m, doc.page.height - 54);
      const available = doc.page.width - 2 * m;
      widths = headings.map((_, i) => i === 1 ? 185 : (available - 185) / (headings.length - 1));
      y += 5;
      doc.rect(m, y, available, 23).fill("#" + teal);
      let x = m;
      headings.forEach((label, index) => {
        doc.font("Helvetica-Bold").fontSize(8).fillColor("white").text(label, x + 5, y + 7, { width: widths[index] - 10, lineBreak: false });
        x += widths[index];
      });
      y += 23;
    };
    pageHeader();
    if (rows.length === 0) doc.font("Helvetica").fillColor("#475569").text("No matching records.", m, y + 12);
    rows.forEach((values, index) => {
      const cells = values.map((value, position) => headings[position] === "Attendance" || headings[position] === "Target"
        ? percent(value == null ? null : value * 100) : String(value ?? ""));
      doc.font("Helvetica").fontSize(8.5);
      const height = Math.max(19, ...cells.map((cell, idx) => doc.heightOfString(cell, { width: widths[idx] - 10 }) + 9));
      if (y + height > doc.page.height - 65) pageHeader();
      if (index % 2 === 0) doc.rect(m, y, doc.page.width - 2 * m, height).fill("#F1F5F9");
      let x = m;
      cells.forEach((cell, idx) => {
        doc.font("Helvetica").fontSize(8.5).fillColor("#0F172A").text(cell, x + 5, y + 4, { width: widths[idx] - 10 });
        x += widths[idx];
      });
      y += height;
    });
  }
  doc.end();
  return finished;
}
