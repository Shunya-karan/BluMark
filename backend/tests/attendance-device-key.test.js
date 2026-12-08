import { generateKeyPairSync, sign } from "node:crypto";
import { describe, expect, it } from "vitest";
import { validateAttendanceDeviceKey } from "../src/utils/attendanceDeviceKey.js";

const identifier = "c".repeat(64);
const enrollment = (curve = "prime256v1") => {
  const keys = generateKeyPairSync("ec", { namedCurve: curve });
  const publicKey = keys.publicKey.export({ type: "spki", format: "der" }).toString("base64");
  const statement = Buffer.from(`BluMark/device-registration/v1\n${identifier}\n${publicKey}`);
  return {
    deviceIdentifier: identifier, publicKey,
    keyProof: sign("sha256", statement, keys.privateKey).toString("base64"),
  };
};

describe("attendance device key enrollment", () => {
  it("validates an Android-compatible P-256 key proof", () => {
    const input = enrollment();
    expect(validateAttendanceDeviceKey(input)).toEqual(input.publicKey);
  });
  it("rejects a proof attached to a different installation", () => {
    expect(() => validateAttendanceDeviceKey({ ...enrollment(), deviceIdentifier: "d".repeat(64) })).toThrow();
  });
  it("rejects a different curve or an incomplete credential", () => {
    expect(() => validateAttendanceDeviceKey(enrollment("secp384r1"))).toThrow();
    expect(() => validateAttendanceDeviceKey({ ...enrollment(), keyProof: undefined })).toThrow();
  });
  it("preserves registration for already installed legacy clients", () => {
    expect(validateAttendanceDeviceKey({ deviceIdentifier: identifier })).toBeUndefined();
  });
});
