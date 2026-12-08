import { createPublicKey, verify } from "node:crypto";
import AppError from "./AppError.js";

const strictBase64 = /^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/;

export function validateAttendanceDeviceKey({ deviceIdentifier, publicKey, keyProof }) {
  if (publicKey === undefined && keyProof === undefined) return undefined;
  try {
    if (!/^[a-f0-9]{64}$/.test(deviceIdentifier) ||
        !publicKey || !keyProof || publicKey.length > 256 || keyProof.length > 128 ||
        !strictBase64.test(publicKey) || !strictBase64.test(keyProof)) throw new Error();
    const der = Buffer.from(publicKey, "base64");
    const key = createPublicKey({ key: der, format: "der", type: "spki" });
    if (key.asymmetricKeyType !== "ec" || key.asymmetricKeyDetails.namedCurve !== "prime256v1" ||
        key.export({ format: "der", type: "spki" }).toString("base64") !== publicKey) throw new Error();
    const statement = Buffer.from(`BluMark/device-registration/v1\n${deviceIdentifier}\n${publicKey}`);
    if (!verify("sha256", statement, key, Buffer.from(keyProof, "base64"))) throw new Error();
    return publicKey;
  } catch {
    throw new AppError("Unable to verify this device's registration key", 400);
  }
}
