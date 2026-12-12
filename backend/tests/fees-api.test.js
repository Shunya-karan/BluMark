import { beforeEach, describe, expect, it, vi } from "vitest";
import request from "supertest";

const m = vi.hoisted(() => ({
  resolveAuthenticatedContext: vi.fn(),
  feeDashboard: vi.fn(),
  feeAssignmentFindMany: vi.fn(),
  feeAssignmentFindFirst: vi.fn(),
  feePaymentCount: vi.fn(),
  feePaymentFindMany: vi.fn(),
  feePaymentFindFirst: vi.fn(),
  feeStructureFindFirst: vi.fn(),
  feeCategoryFindMany: vi.fn(),
  notificationFindFirst: vi.fn(),
  notificationCreate: vi.fn(),
  auditLogCreate: vi.fn(),
  isEmailConfigured: vi.fn(),
  sendFeeReminderEmail: vi.fn(),
}));

vi.mock("../src/modules/auth/auth.service.js", async (importOriginal) => ({
  ...(await importOriginal()),
  resolveAuthenticatedContext: m.resolveAuthenticatedContext,
}));

vi.mock("../src/config/email.js", async (importOriginal) => ({
  ...(await importOriginal()),
  isEmailConfigured: m.isEmailConfigured,
  sendFeeReminderEmail: m.sendFeeReminderEmail,
}));

vi.mock("../src/config/prisma.js", () => {
  const tx = {
    feeAssignment: { findFirst: m.feeAssignmentFindFirst },
    notification: { findFirst: m.notificationFindFirst, create: m.notificationCreate },
    auditLog: { create: m.auditLogCreate },
  };
  return {
    default: {
      $transaction: vi.fn(async (work) => work(tx)),
      feeAssignment: { findMany: m.feeAssignmentFindMany, findFirst: m.feeAssignmentFindFirst },
      feePayment: {
        count: m.feePaymentCount,
        findMany: m.feePaymentFindMany,
        findFirst: m.feePaymentFindFirst,
      },
      feeStructure: { findFirst: m.feeStructureFindFirst },
      feeCategory: { findMany: m.feeCategoryFindMany },
    },
  };
});

vi.mock("../src/repositories/database.repository.js", () => ({
  checkDatabaseConnection: vi.fn(),
  disconnectDatabase: vi.fn(),
}));

const { default: app } = await import("../src/app.js");
const { buildFeeReminderEmailContent } = await import("../src/config/email.js");
const { studentOverview, studentPaymentDetails, getStructure, listCategories, remindFees } =
  await import("../src/modules/fees/fee.service.js");

const studentUser = {
  id: "10000000-0000-4000-8000-000000000001",
  institutionId: "20000000-0000-4000-8000-000000000001",
  role: "STUDENT",
};

const adminUser = {
  id: "10000000-0000-4000-8000-000000000002",
  institutionId: "20000000-0000-4000-8000-000000000001",
  role: "INSTITUTION_ADMIN",
};

beforeEach(() => {
  vi.clearAllMocks();
});

describe("Fees API authorization and validation", () => {
  it("blocks unauthenticated access to new student and admin fee routes", async () => {
    await request(app).get("/api/v1/student/fees/payments").expect(401);
    await request(app).get("/api/v1/student/fees/receipts").expect(401);
    await request(app).get("/api/v1/admin/fees/students").expect(401);
    await request(app).get("/api/v1/admin/fees/payments").expect(401);
    await request(app).get("/api/v1/admin/fees/outstanding").expect(401);
    await request(app).get("/api/v1/admin/fees/receipts").expect(401);
    await request(app).get("/api/v1/admin/fees/reminders").expect(401);
  });

  it("enforces role separation on admin and student fee endpoints", async () => {
    m.resolveAuthenticatedContext.mockResolvedValue({
      user: studentUser,
      institutionId: studentUser.institutionId,
      sessionId: "s1",
      authUser: { id: studentUser.id },
    });
    await request(app).get("/api/v1/admin/fees/students").set("Authorization", "Bearer token").expect(403);
    await request(app).get("/api/v1/admin/fees/payments").set("Authorization", "Bearer token").expect(403);

    m.resolveAuthenticatedContext.mockResolvedValue({
      user: adminUser,
      institutionId: adminUser.institutionId,
      sessionId: "s2",
      authUser: { id: adminUser.id },
    });
    await request(app).get("/api/v1/student/fees/payments").set("Authorization", "Bearer token").expect(403);
  });

  it("rejects invalid query params and invalid UUID path parameters", async () => {
    m.resolveAuthenticatedContext.mockResolvedValue({
      user: adminUser,
      institutionId: adminUser.institutionId,
      sessionId: "s2",
      authUser: { id: adminUser.id },
    });

    await request(app)
      .get("/api/v1/admin/fees/assignments?overdueOnly=invalid&sort=hack")
      .set("Authorization", "Bearer token")
      .expect(400);

    await request(app)
      .get("/api/v1/admin/fees/students?limit=999")
      .set("Authorization", "Bearer token")
      .expect(400);

    await request(app)
      .get("/api/v1/admin/fees/structures/not-a-uuid")
      .set("Authorization", "Bearer token")
      .expect(400);

    await request(app)
      .get("/api/v1/admin/fees/payments/not-a-uuid")
      .set("Authorization", "Bearer token")
      .expect(400);
  });
});

describe("Fees service aggregation and tenant isolation", () => {
  it("computes student overview totals, completion percent, and prioritizes overdue nextInstallment", async () => {
    m.feeAssignmentFindMany
      .mockResolvedValueOnce([{ academicYear: "2026-2027" }, { academicYear: "2025-2026" }])
      .mockResolvedValueOnce([
        {
          id: "a-1",
          studentId: studentUser.id,
          classId: "c-1",
          academicYear: "2026-2027",
          currency: "INR",
          originalMinor: 100000,
          snapshot: { name: "Annual Tuition", items: [] },
          assignedAt: new Date("2026-06-01T00:00:00Z"),
          enrollment: {
            schoolClass: { id: "c-1", name: "TYCS", division: "A" },
            student: { fullName: "Karan Yadav" },
          },
          installments: [
            {
              id: "inst-1",
              position: 1,
              label: "Term 1",
              dueOn: new Date("2020-01-10T00:00:00Z"),
              originalMinor: 50000,
              adjustments: [{ kind: "WAIVER", amountMinor: 5000 }],
              allocations: [{ amountMinor: 25000, payment: { status: "CONFIRMED" } }],
            },
            {
              id: "inst-2",
              position: 2,
              label: "Term 2",
              dueOn: new Date("2099-01-10T00:00:00Z"),
              originalMinor: 50000,
              adjustments: [{ kind: "CHARGE", amountMinor: 2000 }],
              allocations: [{ amountMinor: 10000, payment: { status: "PENDING_CLEARANCE" } }],
            },
          ],
        },
      ]);

    const overview = await studentOverview(studentUser, { academicYear: "2026-2027", page: 1 });
    expect(overview.availableAcademicYears).toEqual(["2026-2027", "2025-2026"]);
    expect(overview.summary).toMatchObject({
      currency: "INR",
      assignmentCount: 1,
      originalMinor: 100000,
      concessionsMinor: 5000,
      chargesMinor: 2000,
      payableMinor: 97000,
      paidMinor: 25000,
      outstandingMinor: 72000,
      overdueMinor: 20000,
      completionPercent: 26,
      status: "PARTIALLY_PAID",
    });
    expect(overview.summary.nextInstallment).toMatchObject({
      id: "inst-1",
      label: "Term 1",
      outstandingMinor: 20000,
      overdueMinor: 20000,
      status: "OVERDUE",
    });
    expect(overview.summary.earliestOverdueInstallment.id).toBe("inst-1");
    expect(overview.assignments[0].className).toBe("TYCS A");
  });

  it("handles zero assignments and zero payable assignments cleanly", async () => {
    m.feeAssignmentFindMany.mockResolvedValueOnce([]).mockResolvedValueOnce([]);
    const empty = await studentOverview(studentUser, { page: 1 });
    expect(empty.summary).toMatchObject({
      status: "NO_FEES",
      payableMinor: 0,
      paidMinor: 0,
      outstandingMinor: 0,
      completionPercent: 0,
      nextInstallment: null,
    });
  });

  it("scopes student payment details and admin structure reads strictly by institutionId and studentId", async () => {
    m.feePaymentFindFirst.mockResolvedValueOnce(null);
    await expect(studentPaymentDetails(studentUser, "30000000-0000-4000-8000-000000000001")).rejects.toThrow(
      "Fee record not found"
    );
    expect(m.feePaymentFindFirst.mock.lastCall[0].where).toMatchObject({
      id: "30000000-0000-4000-8000-000000000001",
      institutionId: studentUser.institutionId,
      assignment: { institutionId: studentUser.institutionId, studentId: studentUser.id },
    });

    m.feeStructureFindFirst.mockResolvedValueOnce(null);
    await expect(getStructure(adminUser, "40000000-0000-4000-8000-000000000001")).rejects.toThrow(
      "Fee record not found"
    );
    expect(m.feeStructureFindFirst.mock.lastCall[0].where).toMatchObject({
      id: "40000000-0000-4000-8000-000000000001",
      institutionId: adminUser.institutionId,
    });
  });

  it("returns category usageCount without breaking existing fields", async () => {
    m.feeCategoryFindMany.mockResolvedValueOnce([
      { id: "cat-1", institutionId: adminUser.institutionId, name: "Tuition", code: "TUITION", active: true, _count: { items: 4 } },
    ]);
    const categories = await listCategories(adminUser);
    expect(categories).toEqual([
      { id: "cat-1", institutionId: adminUser.institutionId, name: "Tuition", code: "TUITION", active: true, usageCount: 4 },
    ]);
  });

  it("builds a styled fee reminder email with BluMark logo CID, INR amounts, and XSS escaping", () => {
    const content = buildFeeReminderEmailContent({
      studentName: "Aarav <script>alert(1)</script>",
      studentNumber: "ST-101",
      institutionName: "BluMark Academy",
      className: "TYCS A",
      structureName: "Annual Tuition 2026-2027",
      academicYear: "2026-2027",
      currency: "INR",
      payableMinor: 4600000,
      paidMinor: 2300000,
      outstandingMinor: 2300000,
      overdueMinor: 2300000,
      installments: [
        {
          label: "Term 1 & Lab",
          dueOn: new Date("2026-09-15T00:00:00Z"),
          outstandingMinor: 2300000,
          status: "OVERDUE",
        },
      ],
    });

    expect(content.subject).toContain("Overdue Fee Reminder");
    expect(content.subject).toContain("₹23,000.00");
    expect(content.html).toContain("cid:blumark-logo");
    expect(content.html).toContain("BluMark Academy");
    expect(content.html).toContain("₹46,000.00");
    expect(content.html).toContain("15 Sept 2026");
    expect(content.html).not.toContain("<script>");
    expect(content.html).toContain("&lt;script&gt;alert(1)&lt;/script&gt;");
    expect(content.attachments).toEqual([
      expect.objectContaining({
        filename: "blumark-logo.png",
        cid: "blumark-logo",
        contentDisposition: "inline",
      }),
    ]);
  });

  it("sends both in-app notification and styled email in remindFees without failing DB write if mail errors", async () => {
    const sampleAssignment = {
      id: "50000000-0000-4000-8000-000000000001",
      structureId: "s-1",
      classId: "c-1",
      studentId: studentUser.id,
      academicYear: "2026-2027",
      currency: "INR",
      originalMinor: 200000,
      snapshot: { name: "Annual Tuition", items: [] },
      assignedAt: new Date("2026-06-01T00:00:00Z"),
      enrollment: {
        institution: { name: "BluMark Demo College" },
        schoolClass: { id: "c-1", name: "TYCS", division: "A" },
        student: {
          id: studentUser.id,
          fullName: "Karan Yadav",
          email: "karan@example.edu",
          studentDetails: { studentNumber: "ST-01" },
        },
      },
      installments: [
        {
          id: "inst-1",
          position: 1,
          label: "Term 1",
          dueOn: new Date("2026-12-25T00:00:00Z"),
          originalMinor: 200000,
          adjustments: [],
          allocations: [],
        },
      ],
      payments: [],
    };

    m.feeAssignmentFindFirst.mockResolvedValue(sampleAssignment);
    m.notificationFindFirst.mockResolvedValue(null);
    m.notificationCreate.mockResolvedValue({ id: "notif-1" });
    m.auditLogCreate.mockResolvedValue({ id: "audit-1" });
    m.isEmailConfigured.mockReturnValue(true);
    m.sendFeeReminderEmail.mockResolvedValueOnce(undefined);

    const okResult = await remindFees(adminUser, sampleAssignment.id);
    expect(okResult).toEqual({ sent: true, emailDelivery: "sent" });
    expect(m.notificationCreate).toHaveBeenCalledTimes(1);
    expect(m.sendFeeReminderEmail).toHaveBeenCalledWith(
      "karan@example.edu",
      expect.objectContaining({
        studentName: "Karan Yadav",
        institutionName: "BluMark Demo College",
        outstandingMinor: 200000,
      })
    );

    const errSpy = vi.spyOn(console, "error").mockImplementation(() => {});
    m.sendFeeReminderEmail.mockRejectedValueOnce(Object.assign(new Error("Gmail error"), { code: "GMAIL_SEND_HTTP_500" }));
    const fallbackResult = await remindFees(adminUser, sampleAssignment.id);
    expect(fallbackResult).toEqual({ sent: true, emailDelivery: "failed" });
    errSpy.mockRestore();
  });
});
