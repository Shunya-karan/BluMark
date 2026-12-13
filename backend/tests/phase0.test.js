import { describe, expect, it } from "vitest";
import { readDeployment } from "../src/config/deployment.js";
import { provisionBulkSchema, activationCompleteSchema } from "../src/modules/auth/auth.validation.js";
import { generateSecureToken, hashToken } from "../src/utils/auth/token.util.js";

describe("deployment configuration", () => {
  it("requires an explicit environment and rejects unknown values", () => {
    expect(() => readDeployment({})).toThrow(/APP_ENV/);
    expect(() => readDeployment({ APP_ENV: "preview" })).toThrow(/APP_ENV/);
  });
  it("permits direct development requests without trusting forwarding headers", () => {
    expect(readDeployment({ APP_ENV: "development" })).toEqual({
      name: "development", requireHttps: false, trustedProxies: [], renderPublicIngress: false,
    });
  });
  it("requires a proxy allowlist for hosted development as well as staging and production", () => {
    for (const env of [{ APP_ENV: "development", NODE_ENV: "production" }, { APP_ENV: "staging" }, { APP_ENV: "production" }]) {
      expect(() => readDeployment(env)).toThrow(/TRUSTED_PROXY_ADDRESSES/);
    }
  });
  it("rejects wildcard, hop-only, and malformed proxy values", () => {
    for (const value of ["true", "1", "0.0.0.0/0", "2001:db8::/129", "127.0.0.1/12/4"]) {
      expect(() => readDeployment({ APP_ENV: "staging", TRUSTED_PROXY_ADDRESSES: value })).toThrow();
    }
    expect(readDeployment({ APP_ENV: "staging", TRUSTED_PROXY_ADDRESSES: "192.0.2.7, 2001:db8::/64" }).trustedProxies)
      .toEqual(["192.0.2.7", "2001:db8::/64"]);
  });
});

describe("activation and bulk request contracts", () => {
  it("hashes distinct opaque tokens consistently", () => {
    const token = generateSecureToken();
    expect(token).not.toBe(generateSecureToken());
    expect(hashToken(token)).toMatch(/^[a-f0-9]{64}$/);
    expect(hashToken(token)).toBe(hashToken(token));
    expect(hashToken(token)).not.toBe(token);
  });
  it("rejects weak passwords and unknown provisioning scope fields", () => {
    expect(activationCompleteSchema.safeParse({ token: generateSecureToken(), password: "short" }).success).toBe(false);
    expect(provisionBulkSchema.safeParse({ users: [{}], institutionId: "client-supplied" }).success).toBe(false);
    expect(provisionBulkSchema.safeParse({ users: [{}], classId: "invalid" }).success).toBe(false);
  });
});
