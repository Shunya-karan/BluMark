import { generateKeyPairSync, sign } from "node:crypto";
import { describe, expect, it } from "vitest";
import { attendanceStatement, createAttendanceProofVerifier } from "../src/utils/bleAttendanceProof.js";

const server = generateKeyPairSync("ed25519");
const teacher = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const student = generateKeyPairSync("ec", { namedCurve: "prime256v1" });
const proofVerifier = createAttendanceProofVerifier(server.privateKey);
const spki = (key) => key.export({ type: "spki", format: "der" }).toString("base64");

async function fixture() {
  const now = new Date("2026-12-08T12:00:00Z");
  const expiresAt = new Date(now.getTime() + 600_000);
  const credential = await proofVerifier.issue({
    sessionId: "session", teacherId: "teacher", institutionId: "institution",
    classId: "class", subjectId: "subject", teacherKey: spki(teacher.publicKey), now, expiresAt,
  });
  const fields = { credential, studentId: "student", deviceId: "device",
    nonce: "03".repeat(16), issuedAt: Math.floor(now.getTime() / 1000) };
  return {
    session: { id: "session", startsAt: now, classSubject: { classId: "class", subjectId: "subject" } },
    enrollment: { studentId: "student" },
    device: { id: "device", institutionId: "institution", profileId: "student", status: "ACTIVE", publicKey: spki(student.publicKey) },
    proof: {
      ...fields,
      teacherSignature: sign("sha256", attendanceStatement("BluMark/attendance-challenge/v2", credential, fields), teacher.privateKey).toString("base64"),
      studentSignature: sign("sha256", attendanceStatement("BluMark/attendance-response/v2", credential, fields), student.privateKey).toString("base64"),
    },
    teacherId: "teacher", institutionId: "institution", now,
  };
}

describe("verified BLE attendance", () => {
  it("verifies both signatures and grants a stable proof digest", async () => {
    const payload = await fixture();
    const receipt = await proofVerifier.verify(payload);
    expect(receipt).toMatch(/^[0-9a-f]{64}$/);
    expect(await proofVerifier.verify(payload)).toBe(receipt);
  });

  it("rejects proofs for a different session, class or institution", async () => {
    const payload = await fixture();
    await expect(proofVerifier.verify({ ...payload, institutionId: "other" })).rejects.toMatchObject({ statusCode: 400 });
    await expect(proofVerifier.verify({ ...payload, session: { ...payload.session, id: "other" } })).rejects.toMatchObject({ statusCode: 400 });
    await expect(proofVerifier.verify({ ...payload, session: {
      ...payload.session, classSubject: { classId: "other", subjectId: "subject" },
    } })).rejects.toMatchObject({ statusCode: 400 });
  });

  it("rejects revoked, unregistered and wrong-owner devices and expired challenges", async () => {
    const payload = await fixture();
    for (const override of [{ status: "REVOKED" }, { publicKey: null }, { profileId: "other" }]) {
      await expect(proofVerifier.verify({ ...payload, device: { ...payload.device, ...override } })).rejects.toMatchObject({ statusCode: 400 });
    }
    const stale = { ...payload, now: new Date(payload.now.getTime() + 31_000) };
    await expect(proofVerifier.verify(stale)).rejects.toMatchObject({
      statusCode: 400, details: { attendanceRecovery: "REQUIRES_REVIEW" },
    });
    await expect(proofVerifier.verify({
      ...stale, proof: { ...stale.proof, nonce: "04".repeat(16) },
    })).rejects.not.toHaveProperty("details");
  });

  it("rejects a modified signed challenge or a credential from an untrusted signer", async () => {
    const payload = await fixture();
    const altered = { ...payload, proof: { ...payload.proof, nonce: "04".repeat(16) } };
    await expect(proofVerifier.verify(altered)).rejects.toMatchObject({ statusCode: 400 });
    const other = createAttendanceProofVerifier(generateKeyPairSync("ed25519").privateKey);
    await expect(other.verify(payload)).rejects.toMatchObject({ statusCode: 400 });
  });
  it("accepts a previous explicitly trusted public key during rotation", async () => {
    const payload = await fixture();
    const newServer = generateKeyPairSync("ed25519");
    const rotated = createAttendanceProofVerifier(newServer.privateKey, server.publicKey);
    expect(await rotated.verify(payload)).toBe(await proofVerifier.verify(payload));
  });
});
