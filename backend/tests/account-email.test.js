import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { assertEmailConfigured, sendActivationEmail, sendPasswordResetEmail } from "../src/config/email.js";

beforeEach(() => {
  vi.stubEnv("APP_ENV", "development");
  vi.stubEnv("NODE_ENV", "test");
  vi.stubEnv("FRONTEND_URL", "https://admin.example.invalid,https://other.example.invalid");
  vi.stubEnv("EMAIL_PROVIDER", "gmail");
  vi.stubEnv("GMAIL_CLIENT_ID", "synthetic-client");
  vi.stubEnv("GMAIL_CLIENT_SECRET", "synthetic-secret");
  vi.stubEnv("GMAIL_REFRESH_TOKEN", "synthetic-refresh");
  vi.stubEnv("GMAIL_SENDER_EMAIL", "sender@example.invalid");
});
afterEach(() => { vi.unstubAllEnvs(); vi.unstubAllGlobals(); });

describe("account email delivery", () => {
  it("rejects missing configuration, placeholders and unsupported providers", () => {
    expect(() => assertEmailConfigured()).not.toThrow();
    for (const [key, value] of [["GMAIL_REFRESH_TOKEN", ""], ["GMAIL_CLIENT_SECRET", "replace-me"], ["EMAIL_PROVIDER", "smtp"], ["GMAIL_SENDER_EMAIL", "invalid"]]) {
      const previous = process.env[key];
      vi.stubEnv(key, value);
      expect(() => assertEmailConfigured()).toThrow(/unavailable/);
      vi.stubEnv(key, previous);
    }
  });

  it.each([
    ["/auth/activate", sendActivationEmail],
    ["/auth/reset-password", sendPasswordResetEmail],
  ])("sends a fragment-only link to %s via the mocked Gmail API", async (route, send) => {
    const fetch = vi.fn()
      .mockResolvedValueOnce(new Response(JSON.stringify({ access_token: "synthetic-oauth" })))
      .mockResolvedValueOnce(new Response("{}"));
    vi.stubGlobal("fetch", fetch);
    await send("student@example.invalid", "synthetic-invitation");
    const [, request] = fetch.mock.calls[1];
    const raw = Buffer.from(JSON.parse(request.body).raw, "base64url").toString("utf8");
    const decoded = raw.includes("Content-Transfer-Encoding: quoted-printable")
      ? raw.replace(/=\r?\n/g, "").replace(/=([0-9A-F]{2})/gi, (_, hex) => String.fromCharCode(parseInt(hex, 16)))
      : raw;
    expect(decoded).toContain(`https://admin.example.invalid${route}#token=synthetic-invitation`);
    expect(decoded).not.toContain("?token=");
    expect(decoded).not.toContain("synthetic-secret");
  });

  it("reports provider errors with a stable code", async () => {
    const fetch = vi.fn().mockResolvedValueOnce(new Response(JSON.stringify({ error: "invalid_grant" }), { status: 400 }));
    vi.stubGlobal("fetch", fetch);
    await expect(sendActivationEmail("student@example.invalid", "synthetic-invitation"))
      .rejects.toMatchObject({ code: "GMAIL_INVALID_GRANT" });
    expect(fetch).toHaveBeenCalledTimes(1);
  });
});
