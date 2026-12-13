import request from "supertest";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { readDeployment } from "../src/config/deployment.js";

const renderEnv = {
  APP_ENV: "development", NODE_ENV: "production", RENDER: "true",
  RENDER_SERVICE_TYPE: "web", RENDER_PUBLIC_INGRESS_ONLY: "true",
};

let app;
beforeAll(async () => {
  for (const [name, value] of Object.entries(renderEnv)) vi.stubEnv(name, value);
  vi.stubEnv("TRUSTED_PROXY_ADDRESSES", "");
  vi.stubEnv("DATABASE_URL", "postgresql://isolated:isolated@127.0.0.1:1/blumark");
  vi.stubEnv("FRONTEND_URL", "https://admin.example.invalid");
  ({ default: app } = await import("../src/app.js"));
}, 30_000);
afterAll(() => vi.unstubAllEnvs());

function api(ip = "203.0.113.5", proto = "https") {
  return request(app).get("/api/v1/unknown")
    .set("CF-Connecting-IP", ip).set("X-Forwarded-Proto", proto);
}

describe("Render public ingress", () => {
  it("runs with one Express hop and an empty proxy allowlist on Render only", () => {
    expect(readDeployment(renderEnv)).toMatchObject({ renderPublicIngress: true, requireHttps: true, trustedProxies: [] });
    expect(app.get("trust proxy")).toBe(1);
    expect(() => readDeployment({ ...renderEnv, RENDER: undefined })).toThrow(/only on a Render web service/);
    expect(() => readDeployment({ ...renderEnv, RENDER_PUBLIC_INGRESS_ONLY: "false" })).toThrow(/TRUSTED_PROXY_ADDRESSES/);
    expect(() => readDeployment({ ...renderEnv, TRUSTED_PROXY_ADDRESSES: "192.0.2.10" })).toThrow(/Choose either/);
  });
  it("lets the HTTP liveness probe through while rejecting API calls without an edge client IP", async () => {
    expect((await request(app).get("/api/health/live")).status).toBe(200);
    expect((await request(app).get("/api/v1/unknown").set("X-Forwarded-Proto", "https")).status).toBe(400);
    expect((await api("203.0.113.5, 203.0.113.6")).status).toBe(400);
  });
  it("requires an unambiguous HTTPS protocol for application requests", async () => {
    expect((await api("203.0.113.5", "http")).status).toBe(426);
    expect((await api("203.0.113.5", "https, http")).status).toBe(426);
  });
  it("keys the existing limiter on the edge IP regardless of X-Forwarded-For", async () => {
    const first = await api("203.0.113.20").set("X-Forwarded-For", "192.0.2.1, 192.0.2.2");
    const same = await api("203.0.113.20").set("X-Forwarded-For", "198.51.100.17");
    const other = await api("203.0.113.21").set("X-Forwarded-For", "198.51.100.17");
    expect([first.status, same.status, other.status]).toEqual([404, 404, 404]);
    expect(first.headers.ratelimit).toContain("r=599");
    expect(same.headers.ratelimit).toContain("r=598");
    expect(other.headers.ratelimit).toContain("r=599");
  });
});
