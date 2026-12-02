import prisma from "../../config/prisma.js";
import AppError from "../../utils/AppError.js";

export function deviceMismatch() {
  return new AppError("This device is not registered for this user.", 403);
}

export async function verifyStudentDevice(profile, identifier, db = prisma) {
  if (profile.role !== "STUDENT") return undefined;
  if (!identifier || identifier.length < 8 || identifier.length > 255) {
    throw deviceMismatch();
  }

  const devices = await db.device.findMany({
    where: {
      institutionId: profile.institutionId,
      OR: [
        { profileId: profile.id, status: { in: ["ACTIVE", "PENDING"] } },
        { deviceIdentifier: identifier },
      ],
    },
    select: { id: true, profileId: true, deviceIdentifier: true, status: true },
  });
  const active = devices.find((device) => device.profileId === profile.id && device.status === "ACTIVE");
  const pending = devices.find((device) => device.profileId === profile.id && device.status === "PENDING");
  const registered = active ?? pending;
  const thisDevice = devices.find((device) => device.deviceIdentifier === identifier);
  if (
    (registered && registered.deviceIdentifier !== identifier) ||
    (thisDevice && (thisDevice.profileId !== profile.id || thisDevice.status === "REVOKED"))
  ) {
    throw deviceMismatch();
  }
  return active?.deviceIdentifier === identifier ? active.id : null;
}
