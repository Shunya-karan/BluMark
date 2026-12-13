import request from "supertest";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";

let app;
beforeAll(async () => {
  vi.stubEnv("APP_ENV", "staging");
  vi.stubEnv("TRUSTED_PROXY_ADDRESSES", "127.0.0.1, ::1, ::ffff:127.0.0.1");
  vi.stubEnv("DATABASE_URL", "postgresql://isolated:isolated@127.0.0.1:1/blumark");
  vi.stubEnv("FRONTEND_URL", "https://admin.example.invalid");
  ({ default: app } = await import("../src/app.js"));
});
afterAll(() => vi.unstubAllEnvs());

describe("hosted HTTP and authorization guards", () => {
  it("rejects direct plain HTTP", async () => {
    expect((await request(app).get("/api/health/live")).status).toBe(426);
  });
  it("accepts a single HTTPS protocol from a trusted peer", async () => {
    expect((await request(app).get("/api/health/live").set("X-Forwarded-Proto", "https")).status).toBe(200);
  });
  it("rejects ambiguous forwarded protocol lists", async () => {
    expect((await request(app).get("/api/health/live").set("X-Forwarded-Proto", "https, http")).status).toBe(426);
  });
  it("rejects a forwarded HTTPS header from an untrusted peer", async () => {
    const original = app.get("trust proxy");
    app.set("trust proxy", ["192.0.2.17"]);
    try {
      expect((await request(app).get("/api/health/live").set("X-Forwarded-Proto", "https")).status).toBe(426);
    } finally {
      app.set("trust proxy", original);
    }
  });
  it("denies unauthenticated bulk provisioning before touching the repository", async () => {
    const response = await request(app).post("/api/v1/auth/provision-users")
      .set("X-Forwarded-Proto", "https").send({ users: [] });
    expect(response.status).toBe(401);
  });
});
