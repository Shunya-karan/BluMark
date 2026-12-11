import { strict as assert } from "node:assert";
import { randomUUID } from "node:crypto";
import prisma from "../src/config/prisma.js";
import { disconnectDatabase } from "../src/repositories/database.repository.js";
import * as fees from "../src/modules/fees/fee.service.js";

// This entry point is expressly for a disposable PostgreSQL database.
const dbUrl = new URL(process.env.DATABASE_URL ?? "");
if (!["127.0.0.1", "localhost"].includes(dbUrl.hostname) || dbUrl.pathname !== "/blumark_ci") {
  throw new Error("Run the fees integration check only against the disposable local blumark_ci database.");
}

async function fixture(code) {
  const institution = await prisma.institution.create({ data: { name: "Example College", code, type: "UNIVERSITY" } });
  const institutionId = institution.id;
  const user = { id: randomUUID(), institutionId };
  const studentId = randomUUID();
  await prisma.profile.createMany({ data: [
    { ...user, fullName: "Test Admin", email: user.id + "@example.invalid", role: "INSTITUTION_ADMIN" },
    { id: studentId, institutionId, fullName: "Test Student", email: studentId + "@example.invalid", role: "STUDENT" },
  ] });
  const schoolClass = await prisma.schoolClass.create({
    data: { institutionId, academicYear: "2026-2027", name: "Test class", code: "T01" },
  });
  await prisma.enrollment.create({ data: { institutionId, studentId, classId: schoolClass.id } });
  return { user, studentId, classId: schoolClass.id };
}

try {
  const { user, studentId, classId } = await fixture("fee-" + randomUUID());
  const other = await fixture("fee-" + randomUUID());
  const category = await fees.createCategory(user, { name: "Tuition", code: "TUITION" });
  const structure = await fees.createStructure(user, {
    classId, name: "Tuition", effectiveOn: "2026-01-01",
    items: [{ categoryId: category.id, label: "Tuition", amountMinor: 10000, mandatory: true }],
    schedule: [{ label: "Annual fees", dueOn: "2026-02-01", amountMinor: 10000 }],
  });
  await fees.publishStructure(user, structure.id);
  const assigned = await Promise.all([
    fees.assignFees(user, structure.id, [studentId]),
    fees.assignFees(user, structure.id, [studentId]),
  ]);
  assert.equal(assigned.reduce((total, row) => total + row.assigned, 0), 1);
  const { assignments } = await fees.listAssignments(user, { studentId, page: 1 });
  const assignmentId = assignments[0].id;
  const assignment = () => fees.assignmentDetailsFor(user, assignmentId);
  const installmentId = (await assignment()).installments[0].id;
  const makePayment = (amountMinor, method = "CASH") => ({
    assignmentId, idempotencyKey: randomUUID(), amountMinor, paidOn: "2026-01-10", method,
    allocations: [{ installmentId, amountMinor }],
  });
  await assert.rejects(fees.assignmentDetailsFor(other.user, assignmentId), { statusCode: 404 });
  await assert.rejects(fees.assignmentDetailsFor(user, assignmentId, other.studentId), { statusCode: 404 });

  const input = makePayment(3000);
  const [payment, duplicate] = await Promise.all([fees.recordPayment(user, input), fees.recordPayment(user, input)]);
  assert.equal(payment.id, duplicate.id);
  assert.equal((await assignment()).outstandingMinor, 7000);
  const concurrent = await Promise.allSettled([makePayment(4500), makePayment(4500)].map(row => fees.recordPayment(user, row)));
  assert.equal(concurrent.filter(row => row.status === "fulfilled").length, 1);
  assert.equal((await assignment()).outstandingMinor, 2500);
  const cheque = await fees.recordPayment(user, { ...makePayment(2500, "CHEQUE"), reference: "TEST-CHEQUE" });
  assert.equal(cheque.status, "PENDING_CLEARANCE");
  assert.equal((await assignment()).outstandingMinor, 2500);
  await fees.changePayment(user, cheque.id, "confirm");
  assert.equal((await assignment()).status, "PAID");
  const receipt = await fees.receiptFor(user, cheque.id, studentId);
  assert.equal(receipt.receiptSnapshot.outstandingMinor, 0);
  await assert.rejects(fees.receiptFor(user, cheque.id, other.studentId), { statusCode: 404 });
  await fees.changePayment(user, payment.id, "reverse", "Duplicate cash entry");
  assert.equal((await assignment()).outstandingMinor, 3000);
  await fees.adjustFees(user, { assignmentId, installmentId, kind: "WAIVER", amountMinor: 3000, reason: "Approved fee waiver" });
  assert.equal((await assignment()).status, "PAID");
  console.log("PostgreSQL fees integration check passed.");
} finally {
  await disconnectDatabase();
}
