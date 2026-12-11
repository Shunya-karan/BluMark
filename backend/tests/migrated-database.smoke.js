// Run after deploying migrations to a disposable database.
import request from "supertest";
import app from "../src/app.js";
import { disconnectDatabase } from "../src/repositories/database.repository.js";

try {
  await request(app).get("/api/health/live").expect(200);
  await request(app).get("/api/health/db").expect(200);
  await request(app).get("/api/health/ready").expect(200);
  console.log("Migrated database passed the readiness smoke check.");
} finally {
  await disconnectDatabase();
}
