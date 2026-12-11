import { beforeEach, describe, expect, it, vi } from "vitest";
import request from "supertest";
import app from "../src/app.js";
import {
  checkApplicationSchema,
  checkDatabaseConnection,
} from "../src/repositories/database.repository.js";

vi.mock("../src/repositories/database.repository.js", () => ({
  checkApplicationSchema: vi.fn(),
  checkDatabaseConnection: vi.fn(),
}));

beforeEach(() => {
  vi.resetAllMocks();
});

describe("API health", () => {
  it("reports liveness without touching the database", async () => {
    const response = await request(app).get("/api/health/live").expect(200);
    expect(response.headers["cache-control"]).toBe("no-store");
    expect(checkDatabaseConnection).not.toHaveBeenCalled();
    expect(checkApplicationSchema).not.toHaveBeenCalled();
  });

  it("distinguishes successful connectivity from a missing schema", async () => {
    checkApplicationSchema.mockRejectedValue(new Error("Missing private column"));
    await request(app).get("/api/health/db").expect(200);
    const response = await request(app).get("/api/health/ready").expect(503);
    expect(response.body).toEqual({ success: false, message: "API not ready" });
    expect(response.headers["cache-control"]).toBe("no-store");
  });

  it("reports readiness after a successful schema check", async () => {
    await request(app).get("/api/health/ready").expect(200);
    expect(checkApplicationSchema).toHaveBeenCalledOnce();
  });

  it("reports unavailable database connectivity", async () => {
    checkDatabaseConnection.mockRejectedValue(new Error("Connection refused"));
    await request(app).get("/api/health/db").expect(503);
  });
});
