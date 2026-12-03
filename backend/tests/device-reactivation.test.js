import { beforeEach, expect, it, vi } from "vitest";
import { reactivateDevice, releaseDevice } from "../src/modules/admin/devices/device.service.js";

const tx = vi.hoisted(() => ({
  device: { findFirst: vi.fn(), update: vi.fn(), updateMany: vi.fn() },
  $queryRaw: vi.fn(),
  auditLog: { create: vi.fn() },
}));
vi.mock("../src/config/prisma.js", () => ({
  default: { $transaction: (operation) => operation(tx) },
}));

const admin = { id: "admin", institutionId: "college", role: "INSTITUTION_ADMIN" };
const revoked = { id: "device", profileId: "student", deviceIdentifier: "phone", status: "REVOKED" };

beforeEach(() => {
  vi.resetAllMocks();
  tx.$queryRaw.mockResolvedValue([{ id: revoked.profileId }]);
});

it("reactivates a revoked registration for its existing student", async () => {
  tx.device.findFirst.mockResolvedValueOnce(revoked).mockResolvedValueOnce(revoked).mockResolvedValueOnce(null);
  await reactivateDevice(admin, revoked.id);
  expect(tx.device.update).toHaveBeenCalledWith(expect.objectContaining({
    where: { id: revoked.id }, data: expect.objectContaining({ status: "ACTIVE" }),
  }));
});

it("blocks reactivation when another registration is active or pending", async () => {
  tx.device.findFirst.mockResolvedValueOnce(revoked).mockResolvedValueOnce(revoked).mockResolvedValueOnce({ id: "other" });
  await expect(reactivateDevice(admin, revoked.id)).rejects.toMatchObject({ statusCode: 409 });
  expect(tx.device.findFirst.mock.calls[2][0].where.status.in).toEqual(["ACTIVE", "PENDING"]);
  expect(tx.device.update).not.toHaveBeenCalled();
});

it("releases the identifier and retains the historical device record", async () => {
  tx.device.findFirst.mockResolvedValue(revoked);
  tx.device.updateMany.mockResolvedValue({ count: 1 });
  await releaseDevice(admin, revoked.id, "Phone reassigned");
  expect(tx.device.updateMany).toHaveBeenCalledWith({
    where: { id: revoked.id, institutionId: admin.institutionId, status: { in: ["REVOKED", "REJECTED"] } },
    data: expect.objectContaining({ status: "RELEASED", deviceIdentifier: null, releasedIdentifier: "phone" }),
  });
  expect(tx.auditLog.create.mock.calls[0][0].data.action).toBe("DEVICE_RELEASED");
});
