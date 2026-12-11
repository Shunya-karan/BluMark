import { PassThrough } from "node:stream";
import { describe, expect, it } from "vitest";
import request from "supertest";
import app from "../src/app.js";
import { balances } from "../src/modules/fees/fee.service.js";
import { createReceipt } from "../src/modules/fees/fee.receipts.js";

const fee = (allocations = [], adjustments = []) => ({
  installments: [{ originalMinor: 10000, dueOn: new Date("2026-03-01"), allocations, adjustments }],
});
const pay = (amountMinor, status) => ({ amountMinor, payment: { status } });

describe("Fees", () => {
  it("combines confirmed allocations and adjustments in integer minor units", () => {
    expect(balances(fee([
      pay(3101, "CONFIRMED"), pay(100, "CONFIRMED"),
      pay(2000, "REVERSED"), pay(1200, "PENDING_CLEARANCE"),
    ], [{ kind: "WAIVER", amountMinor: 200 }, { kind: "CHARGE", amountMinor: 1 }]), "2026-03-02"))
      .toMatchObject({ payableMinor: 9801, paidMinor: 3201, outstandingMinor: 6600,
        overdueMinor: 6600, status: "PARTIALLY_PAID" });
  });

  it("keeps amounts due today out of overdue and handles full waivers", () => {
    expect(balances(fee(), "2026-03-01")).toMatchObject({ status: "UNPAID", overdueMinor: 0 });
    expect(balances(fee([], [{ kind: "WAIVER", amountMinor: 10000 }]), "2026-03-02"))
      .toMatchObject({ status: "PAID", paidMinor: 0, outstandingMinor: 0 });
  });

  it("keeps financial endpoints behind role authentication middleware", async () => {
    await request(app).get("/api/v1/admin/fees/assignments").expect(401);
    await request(app).get("/api/v1/student/fees/overview").expect(401);
    await request(app).post("/api/v1/admin/fees/payments").send({ amountMinor: 100 }).expect(401);
  });

  it("writes a real PDF receipt", async () => {
    const stream = new PassThrough();
    const chunks = [];
    stream.on("data", (chunk) => chunks.push(chunk));
    await createReceipt({
      receiptSnapshot: { currency: "INR", fee: "Tuition", academicYear: "2026-2027",
        outstandingMinor: 0, allocations: [{ label: "Tuition", amountMinor: 2500 }] },
      status: "CONFIRMED", receiptNumber: "BM-TEST", paidOn: new Date("2026-01-01"),
      amountMinor: 2500, method: "CASH",
    }, stream);
    const output = Buffer.concat(chunks);
    expect(output.subarray(0, 5).toString()).toBe("%PDF-");
    expect(output.subarray(-10).toString()).toContain("%%EOF");
  });
});
