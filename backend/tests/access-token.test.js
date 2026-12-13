import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";

let jwt;
beforeAll(async () => {
  vi.stubEnv("JWT_ACCESS_SECRET", "synthetic-phase-zero-testing-key-with-no-deployment-use");
  vi.stubEnv("JWT_ACCESS_TTL_SECONDS", "900");
  jwt = await import("../src/config/jwt.js");
});
afterAll(() => vi.unstubAllEnvs());

describe("existing access token policy", () => {
  const identity = { profileId: "synthetic-profile", sessionId: "synthetic-session" };
  it("preserves subject and session claims and uses the configured TTL", async () => {
    const token = await jwt.signAccessToken(identity);
    const claims = await jwt.verifyAccessToken(token);
    expect(claims).toMatchObject({ sub: identity.profileId, sid: identity.sessionId, typ: "access" });
    expect(claims.exp - claims.iat).toBe(900);
  });
  it("rejects a token issued beyond its configured expiration", async () => {
    const token = await jwt.signAccessToken({ ...identity, now: new Date(Date.now() - 901_000) });
    await expect(jwt.verifyAccessToken(token)).rejects.toMatchObject({ code: "ERR_JWT_EXPIRED" });
  });
});
