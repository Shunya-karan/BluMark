import { createHash, createPrivateKey, createPublicKey, verify } from "node:crypto";
import { SignJWT, jwtVerify } from "jose";
import AppError from "./AppError.js";

const issuer = "blumark-ble";
const audience = "blumark-attendance-v2";

function rejectProof() {
  return new AppError("Unable to verify this Bluetooth attendance proof", 400);
}

export function readBlePublicKey(encoded) {
  if (typeof encoded !== "string" || encoded.length > 256) throw rejectProof();
  try {
    const key = createPublicKey({ key: Buffer.from(encoded, "base64"), format: "der", type: "spki" });
    if (key.asymmetricKeyType !== "ec" || key.asymmetricKeyDetails.namedCurve !== "prime256v1" ||
        key.export({ format: "der", type: "spki" }).toString("base64") !== encoded) throw rejectProof();
    return key;
  } catch {
    throw rejectProof();
  }
}

function hash(value) {
  return createHash("sha256").update(value).digest("hex");
}

function verifySignature(encoded, bytes, key) {
  const signature = Buffer.from(encoded, "base64");
  if (signature.length > 80 || signature.toString("base64") !== encoded ||
      !verify("sha256", bytes, key, signature)) throw rejectProof();
}

export function attendanceStatement(domain, credential, { studentId, deviceId, nonce, issuedAt }) {
  return Buffer.from(JSON.stringify([domain, hash(credential), studentId, deviceId, nonce, issuedAt]));
}

export function createAttendanceProofVerifier(privateKey, previousPublicKey) {
  if (privateKey.asymmetricKeyType !== "ed25519") throw new Error("BLE credentials require Ed25519");
  const publicKey = createPublicKey(privateKey);
  const kidFor = (key) => hash(key.export({ format: "der", type: "spki" })).slice(0, 32);
  const keyId = kidFor(publicKey);
  const trustedKeys = new Map([[keyId, publicKey]]);
  if (previousPublicKey) {
    if (previousPublicKey.asymmetricKeyType !== "ed25519") throw new Error("Invalid previous BLE public key");
    trustedKeys.set(kidFor(previousPublicKey), previousPublicKey);
  }
  return {
    async issue({ sessionId, teacherId, institutionId, classId, subjectId, sessionCode, teacherKey, expiresAt, now }) {
      readBlePublicKey(teacherKey);
      const iat = Math.floor(now.getTime() / 1000);
      const exp = Math.floor(expiresAt.getTime() / 1000);
      if (exp <= iat) throw new AppError("Attendance session has expired", 409);
      return new SignJWT({ v: 2, sessionId, institutionId, classId, subjectId, sessionCode, teacherKey })
        .setProtectedHeader({ alg: "EdDSA", typ: "blumark-ble-session+jwt", kid: keyId })
        .setIssuer(issuer).setAudience(audience).setSubject(teacherId)
        .setIssuedAt(iat).setExpirationTime(exp).sign(privateKey);
    },
    async verify({ session, enrollment, device, proof, teacherId, institutionId, now, receiptOnly = false }) {
      if (!Number.isSafeInteger(proof.issuedAt) || proof.issuedAt > Math.floor(now.getTime() / 1000) + 5) throw rejectProof();
      const verificationTime = receiptOnly ? new Date(proof.issuedAt * 1000) : now;
      let claims, header;
      try {
        ({ payload: claims, protectedHeader: header } = await jwtVerify(proof.credential, (protectedHeader) => {
          const trusted = trustedKeys.get(protectedHeader.kid);
          if (!trusted) throw rejectProof();
          return trusted;
        }, {
          algorithms: ["EdDSA"], issuer, audience, currentDate: verificationTime,
          requiredClaims: ["iat", "exp", "sub"],
        }));
      } catch {
        throw rejectProof();
      }
      if (header.typ !== "blumark-ble-session+jwt" || !trustedKeys.has(header.kid) ||
          claims.v !== 2 || claims.sub !== teacherId || claims.institutionId !== institutionId ||
          claims.sessionId !== session.id || claims.sessionCode !== session.sessionCode || claims.classId !== session.classSubject.classId ||
          claims.subjectId !== session.classSubject.subjectId ||
          device.id !== proof.deviceId || device.profileId !== proof.studentId ||
          device.institutionId !== institutionId || device.status !== "ACTIVE" ||
          !enrollment || enrollment.studentId !== proof.studentId || !device.publicKey) throw rejectProof();
      const seconds = Math.floor(now.getTime() / 1000);
      if (!/^[a-f0-9]{32}$/.test(proof.nonce) || !Number.isSafeInteger(proof.issuedAt) ||
          proof.issuedAt < claims.iat || proof.issuedAt >= claims.exp ||
          proof.issuedAt < Math.floor(session.startsAt.getTime() / 1000)) throw rejectProof();

      verifySignature(proof.teacherSignature,
        attendanceStatement("BluMark/attendance-challenge/v2", proof.credential, proof),
        readBlePublicKey(claims.teacherKey));
      const studentStatement = attendanceStatement("BluMark/attendance-response/v2", proof.credential, proof);
      verifySignature(proof.studentSignature, studentStatement, readBlePublicKey(device.publicKey));
      if (!receiptOnly && proof.issuedAt < seconds - 30) {
        throw new AppError("Bluetooth check-in arrived too late for automatic confirmation", 400,
          { attendanceRecovery: "REQUIRES_REVIEW" });
      }
      return hash(studentStatement);
    },
  };
}

let verifier;
export function attendanceProofVerifier() {
  if (process.env.BLE_VERIFIED_ATTENDANCE_ENABLED !== "true" || !process.env.BLE_SESSION_SIGNING_KEY_PEM) {
    throw new AppError("Verified Bluetooth attendance is unavailable", 503);
  }
  if (!verifier) {
    const previous = process.env.BLE_SESSION_PREVIOUS_PUBLIC_KEY_SPKI;
    verifier = createAttendanceProofVerifier(
      createPrivateKey(process.env.BLE_SESSION_SIGNING_KEY_PEM.replace(/\\n/g, "\n")),
      previous ? createPublicKey({ key: Buffer.from(previous, "base64"), type: "spki", format: "der" }) : undefined,
    );
  }
  return verifier;
}
