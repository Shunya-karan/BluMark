import PDFDocument from "pdfkit";
import { pipeline } from "node:stream/promises";

const money = (minor, currency) => currency + " " + (minor / 100).toLocaleString("en-IN", {
  minimumFractionDigits: 2, maximumFractionDigits: 2,
});

export async function createReceipt(receipt, output) {
  const doc = new PDFDocument({ size: "A4", margin: 52, info: { Title: "BluMark Fee Receipt" } });
  const { receiptSnapshot: data, status, receiptNumber, paidOn, amountMinor, method, reference } = receipt;
  const transfer = pipeline(doc, output);
  doc.fontSize(14).fillColor("#086C70").text("BluMark");
  doc.moveDown(0.4).fontSize(24).fillColor("#102A43").text("Fee receipt");
  doc.fontSize(12).text(data.institutionName ?? "").moveDown();
  if (status === "REVERSED") doc.fillColor("#9f1239").text("REVERSED | This payment is void.").fillColor("#102A43").moveDown();
  const write = (label, value) => { if (value) doc.text(label + "  " + value).moveDown(0.4); };
  write("Receipt", receiptNumber);
  write("Student", [data.studentName, data.studentNumber].filter(Boolean).join(" · "));
  write("Class", data.className);
  write("Academic year", data.academicYear);
  write("Fee structure", data.fee);
  write("Payment date", paidOn.toISOString().slice(0, 10));
  write("Payment method", method.replaceAll("_", " "));
  write("Reference", reference);
  write("Recorded by", data.recorder);
  doc.moveDown().fontSize(15).fillColor("#086C70").text("Amount paid  " + money(amountMinor, data.currency));
  doc.moveDown().fontSize(11).fillColor("#102A43");
  for (const item of data.allocations) write(item.label, money(item.amountMinor, data.currency));
  write("Balance at confirmation", money(data.outstandingMinor, data.currency));
  write("Receipt issued", data.issuedAt);
  doc.end();
  await transfer;
}
