import { beforeEach, describe, expect, it, vi } from "vitest";

const prisma = vi.hoisted(() => {
  const tx = {
    $queryRaw: vi.fn(),
    attendanceSession: {
      findFirst: vi.fn(),
      updateMany: vi.fn(),
    },
    device: { findMany: vi.fn(), findFirst: vi.fn() },
    auditLog: { findFirst: vi.fn(), create: vi.fn() },
    attendanceSessionStudent: { findFirst: vi.fn(), findMany: vi.fn() },
    enrollment: {
      findFirst: vi.fn(),
      findMany: vi.fn(),
    },
    attendanceRecord: {
      findFirst: vi.fn(),
      findMany: vi.fn(),
      create: vi.fn(),
      createMany: vi.fn(),
    },
  };

  return {
    tx,
    $transaction: vi.fn(),
  };
});

vi.mock("../src/config/prisma.js", () => ({ default: prisma }));

const repository = await import("../src/modules/teachers/teacher.repository.js");

const sessionContext = {
  teacherId: "10000000-0000-4000-8000-000000000001",
  institutionId: "20000000-0000-4000-8000-000000000001",
  sessionId: "30000000-0000-4000-8000-000000000001",
};

beforeEach(() => {
  vi.clearAllMocks();
  prisma.$transaction.mockImplementation((callback) => callback(prisma.tx));
  prisma.tx.attendanceSession.updateMany.mockResolvedValue({ count: 1 });
});

describe("teacher attendance repository lifecycle", () => {
  it("expires an overdue active session when it is ended", async () => {
    const expiresAt = new Date(Date.now() - 1000);
    prisma.tx.attendanceSession.findFirst
      .mockResolvedValueOnce({ status: "ACTIVE", expiresAt })
      .mockResolvedValueOnce({ id: sessionContext.sessionId, status: "EXPIRED" });

    const result = await repository.endTeacherAttendanceSession(sessionContext);

    expect(prisma.tx.attendanceSession.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ status: "ACTIVE" }),
        data: expect.objectContaining({ status: "EXPIRED", endedAt: expect.any(Date) }),
      }),
    );
    expect(result).toEqual({
      conflict: false,
      session: { id: sessionContext.sessionId, status: "EXPIRED" },
    });
  });

  it("returns completed sessions unchanged on repeated end requests", async () => {
    const completed = { id: sessionContext.sessionId, status: "COMPLETED" };
    prisma.tx.attendanceSession.findFirst
      .mockResolvedValueOnce({ status: "COMPLETED", expiresAt: new Date() })
      .mockResolvedValueOnce(completed);

    const result = await repository.endTeacherAttendanceSession(sessionContext);

    expect(result).toEqual({ conflict: false, session: completed });
    expect(prisma.tx.attendanceSession.updateMany).not.toHaveBeenCalled();
  });

  it("does not create another record for an identical manual attendance retry", async () => {
    const now = new Date();
    const record = { id: "record-id", status: "PRESENT", method: "MANUAL" };
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      status: "ACTIVE",
      expiresAt: new Date(now.getTime() + 60_000),
      classSubject: { classId: "class-id" },
    });
    prisma.tx.enrollment.findFirst.mockResolvedValue({ id: "enrollment-id" });
    prisma.tx.attendanceRecord.findFirst
      .mockResolvedValueOnce({ id: record.id, status: "PRESENT", notes: null })
      .mockResolvedValueOnce(record);

    const result = await repository.manuallyMarkStudentAttendance({
      ...sessionContext,
      studentId: "student-id",
      status: "PRESENT",
    });

    expect(result).toEqual({ conflict: false, record, alreadyMarked: true });
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });

  it("requires active enrollment before accepting manual attendance", async () => {
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      status: "ACTIVE",
      expiresAt: new Date(Date.now() + 60_000),
      classSubject: { classId: "class-id" },
    });
    prisma.tx.enrollment.findFirst.mockResolvedValue(null);

    const result = await repository.manuallyMarkStudentAttendance({
      ...sessionContext,
      studentId: "student-id",
      status: "PRESENT",
    });

    expect(result).toEqual({ studentNotEnrolled: true });
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });

  it("uses the captured roster for new sessions instead of current enrollment", async () => {
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      id: sessionContext.sessionId,
      status: "ACTIVE",
      expiresAt: new Date(Date.now() + 60_000),
      rosterCaptured: true,
    });
    prisma.tx.attendanceSessionStudent.findMany.mockResolvedValue([]);

    const result = await repository.bulkMarkStudentsAttendance({
      ...sessionContext,
      records: [{ studentId: "late-joiner", status: "PRESENT" }],
    });

    expect(result).toEqual({ invalidStudents: ["late-joiner"] });
    expect(prisma.tx.attendanceSessionStudent.findMany).toHaveBeenCalledWith({
      where: {
        institutionId: sessionContext.institutionId,
        sessionId: sessionContext.sessionId,
        studentId: { in: ["late-joiner"] },
      },
      select: { studentId: true },
    });
    expect(prisma.tx.enrollment.findMany).not.toHaveBeenCalled();
    expect(prisma.tx.attendanceRecord.createMany).not.toHaveBeenCalled();
  });

  it("expires overdue sessions and rejects late attendance attempts", async () => {
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      status: "ACTIVE",
      expiresAt: new Date(Date.now() - 1000),
      classSubject: { classId: "class-id" },
    });

    const result = await repository.manuallyMarkStudentAttendance({
      ...sessionContext,
      studentId: "student-id",
      status: "PRESENT",
    });

    expect(result).toMatchObject({
      conflict: true,
      reason: "SESSION_EXPIRED",
      status: "EXPIRED",
    });
    expect(prisma.tx.attendanceSession.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ status: "EXPIRED" }),
      }),
    );
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });

  it.each(["COMPLETED", "CANCELLED", "EXPIRED"])(
    "rejects live bulk creation for a %s session",
    async (status) => {
      prisma.tx.attendanceSession.findFirst.mockResolvedValue({ status });
      const result = await repository.bulkMarkStudentsAttendance({
        ...sessionContext,
        records: [{ studentId: "student-id", status: "PRESENT" }],
      });
      expect(result).toMatchObject({ conflict: true, reason: "SESSION_NOT_ACTIVE" });
      expect(prisma.tx.attendanceRecord.createMany).not.toHaveBeenCalled();
    },
  );

  it.each(["student-id", "another-student"])("validates ownership of the BLE device before storing it (%s)", async (profileId) => {
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      status: "ACTIVE", expiresAt: new Date(Date.now() + 60000), classSubject: { classId: "class-id" },
    });
    prisma.tx.enrollment.findMany.mockResolvedValue([{ studentId: "student-id" }]);
    prisma.tx.device.findMany.mockResolvedValue([{ id: "device-id", profileId }]);
    prisma.tx.attendanceRecord.findMany.mockResolvedValue([]);
    const result = await repository.bulkMarkStudentsAttendance({
      ...sessionContext, ble: true,
      records: [{ studentId: "student-id", deviceId: "device-id", status: "PRESENT" }],
    });
    expect(prisma.tx.device.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { institutionId: sessionContext.institutionId, status: "ACTIVE", id: { in: ["device-id"] } },
    }));
    if (profileId !== "student-id") {
      expect(result).toEqual({ invalidDevices: true });
      expect(prisma.tx.attendanceRecord.createMany).not.toHaveBeenCalled();
    } else {
      expect(prisma.tx.attendanceRecord.createMany).toHaveBeenCalledWith({
        data: [expect.objectContaining({ method: "BLE", deviceId: "device-id", status: "PRESENT" })],
      });
    }
  });

  it("returns existing matching bulk records without inserting duplicates", async () => {
    const studentId = "student-id";
    const existing = [{ studentId, status: "PRESENT", notes: null }];
    const record = { id: "record-id", status: "PRESENT", method: "MANUAL" };
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      status: "ACTIVE",
      expiresAt: new Date(Date.now() + 60_000),
      classSubject: { classId: "class-id" },
    });
    prisma.tx.enrollment.findMany.mockResolvedValue([{ studentId }]);
    prisma.tx.attendanceRecord.findMany
      .mockResolvedValueOnce(existing)
      .mockResolvedValueOnce([record]);

    const result = await repository.bulkMarkStudentsAttendance({
      ...sessionContext,
      records: [{ studentId, status: "PRESENT" }],
    });

    expect(result).toEqual({ success: true, records: [record] });
    expect(prisma.tx.attendanceRecord.createMany).not.toHaveBeenCalled();
  });
});

describe("verified BLE attendance transaction", () => {
  const proof = { studentId: "student-id", deviceId: "device-id", nonce: "ab".repeat(16) };
  const record = { id: "record-id", status: "PRESENT", method: "BLE", deviceId: "device-id" };
  let verifyProof;
  beforeEach(() => {
    verifyProof = vi.fn().mockResolvedValue("proof-digest");
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      id: sessionContext.sessionId, rosterCaptured: true, status: "ACTIVE",
      startsAt: new Date(Date.now() - 1_000), expiresAt: new Date(Date.now() + 60_000),
      classSubject: { classId: "class", subjectId: "subject" },
    });
    prisma.tx.enrollment.findFirst.mockResolvedValue({ studentId: proof.studentId });
    prisma.tx.attendanceSessionStudent.findFirst.mockResolvedValue({ studentId: proof.studentId });
    prisma.tx.device.findFirst.mockResolvedValue({ id: proof.deviceId });
    prisma.tx.auditLog.findFirst.mockResolvedValue(null);
    prisma.tx.attendanceRecord.findFirst.mockResolvedValue(null);
    prisma.tx.attendanceRecord.create.mockResolvedValue(record);
  });

  it("records verified provenance alongside attendance", async () => {
    expect(await repository.recordVerifiedBleAttendance({ ...sessionContext, proof, verifyProof }))
      .toEqual({ record, verified: true, reused: false });
    expect(prisma.tx.auditLog.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        institutionId: sessionContext.institutionId, entityId: sessionContext.sessionId,
        action: "ATTENDANCE_BLE_V2_VERIFIED",
        details: expect.objectContaining({ recordId: record.id, proofHash: "proof-digest" }),
      }),
    });
  });

  it("returns an idempotent receipt without writing a second record", async () => {
    prisma.tx.auditLog.findFirst.mockResolvedValue({ details: { proofHash: "proof-digest", recordId: record.id } });
    prisma.tx.attendanceRecord.findFirst.mockResolvedValue(record);
    expect(await repository.recordVerifiedBleAttendance({ ...sessionContext, proof, verifyProof }))
      .toEqual({ record, verified: true, reused: true });
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
    expect(prisma.tx.auditLog.create).not.toHaveBeenCalled();
  });

  it("retrieves a stored receipt after expiry without creating attendance", async () => {
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      id: sessionContext.sessionId, status: "EXPIRED", expiresAt: new Date(0),
      rosterCaptured: false, classSubject: { classId: "class", subjectId: "subject" },
    });
    prisma.tx.auditLog.findFirst.mockResolvedValue({ details: { proofHash: "proof-digest", recordId: record.id } });
    prisma.tx.attendanceRecord.findFirst.mockResolvedValue(record);
    expect(await repository.recordVerifiedBleAttendance({ ...sessionContext, proof, verifyProof }))
      .toEqual({ record, verified: true, reused: true });
    expect(verifyProof).toHaveBeenCalledWith(expect.objectContaining({ receiptOnly: true }));
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });

  it("does not create a new record after expiry", async () => {
    prisma.tx.attendanceSession.findFirst.mockResolvedValue({
      id: sessionContext.sessionId, status: "EXPIRED", expiresAt: new Date(0),
      rosterCaptured: false, classSubject: { classId: "class", subjectId: "subject" },
    });
    expect(await repository.recordVerifiedBleAttendance({ ...sessionContext, proof, verifyProof }))
      .toEqual({ conflict: true, requiresReview: true });
    expect(verifyProof).not.toHaveBeenCalled();
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });

  it("rejects a reused nonce with different evidence and never creates attendance", async () => {
    prisma.tx.auditLog.findFirst.mockResolvedValue({ details: { proofHash: "previous-digest", recordId: record.id } });
    expect(await repository.recordVerifiedBleAttendance({ ...sessionContext, proof, verifyProof }))
      .toEqual({ conflict: true });
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });

  it("leaves attendance unchanged when the device is revoked", async () => {
    prisma.tx.device.findFirst.mockResolvedValue(null);
    expect(await repository.recordVerifiedBleAttendance({ ...sessionContext, proof, verifyProof }))
      .toEqual({ invalid: true });
    expect(verifyProof).not.toHaveBeenCalled();
    expect(prisma.tx.attendanceRecord.create).not.toHaveBeenCalled();
  });
});
