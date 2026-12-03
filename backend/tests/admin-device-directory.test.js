import { beforeEach, expect, it, vi } from "vitest";

const prisma = vi.hoisted(() => ({
  device: { count: vi.fn(), findMany: vi.fn() },
  deviceReplacementRequest: { count: vi.fn(), findMany: vi.fn() },
}));
vi.mock("../src/config/prisma.js", () => ({ default: prisma }));
const repository = await import("../src/modules/admin/devices/device.repository.js");

beforeEach(() => {
  vi.clearAllMocks();
  prisma.device.count.mockResolvedValue(0);
  prisma.device.findMany.mockResolvedValue([]);
  prisma.deviceReplacementRequest.count.mockResolvedValue(0);
  prisma.deviceReplacementRequest.findMany.mockResolvedValue([]);
});

it.each([
  ["device registrations", "findDevices", "device", "student"],
  ["replacement requests", "findReplacementRequests", "deviceReplacementRequest", "requester"],
])("includes active student classes in institution-scoped %s", async (_, method, model, studentField) => {
  await repository[method]({
    institutionId: "institution-id", status: "PENDING",
    skip: 0, take: 1, sortOrder: "desc",
  });
  const query = prisma[model].findMany.mock.calls[0][0];
  expect(query.where).toEqual({ institutionId: "institution-id", status: "PENDING" });
  expect(query.select[studentField].select.studentDetails.select.studentNumber).toBe(true);
  expect(query.select[studentField].select.enrollments).toMatchObject({
    where: { isActive: true },
    select: { schoolClass: { select: { name: true, division: true } } },
  });
});
