import express from "express";
import { readDeployment } from "./config/deployment.js";
import { randomUUID } from "node:crypto";
import rateLimit from "express-rate-limit";
import helmet from "helmet";
import swaggerUi from "swagger-ui-express";
import { checkApplicationSchema, checkDatabaseConnection } from "./repositories/database.repository.js";
import openApi from "./config/swagger.js";
import { createCorsMiddleware } from "./config/cors.js";
import authRoutes from "./modules/auth/auth.routes.js";
import studentRoutes from "./modules/students/student.routes.js";
import teacherRoutes from "./modules/teachers/teacher.routes.js";
import adminRoutes from "./modules/admin/admin.routes.js";
import academicRoutes from "./modules/admin/academics/academic.routes.js";
import timetableRoutes from "./modules/admin/timetable/timetable.routes.js";
import userRoutes from "./modules/admin/users/user.routes.js";
import deviceRoutes from "./modules/admin/devices/device.routes.js";
import notificationRoutes from "./modules/admin/notifications/notification.routes.js";

import notFound from "./middleware/not-found.js";
import errorHandler from "./middleware/error-handler.js";

const app = express();

const deployment = readDeployment();
app.set("trust proxy", deployment.trustedProxies.length ? deployment.trustedProxies : false);
app.use((req, res, next) => {
  req.id = randomUUID();
  res.setHeader("X-Request-ID", req.id);
  next();
});
app.use(helmet());
app.use((req, res, next) => {
  if (deployment.requireHttps && (!req.secure || (req.get("x-forwarded-proto") && req.get("x-forwarded-proto").trim() !== "https"))) {
    return res.status(426).json({ success: false, message: "HTTPS is required" });
  }
  next();
});
app.use(createCorsMiddleware());
app.use("/api/v1", rateLimit({
  windowMs: 60_000,
  limit: 600,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { success: false, message: "Too many requests. Try again shortly." },
}));
app.use("/api/v1/auth", (_req, res, next) => {
  res.setHeader("Cache-Control", "no-store");
  next();
});
app.use("/api/docs", (_req, res, next) => {
  res.setHeader(
    "Content-Security-Policy",
    "default-src 'self'; base-uri 'self'; frame-ancestors 'none'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; connect-src 'self'",
  );
  next();
});
app.use(express.json({ limit: "1mb" }));
app.use("/api/health", (_req, res, next) => {
  res.setHeader("Cache-Control", "no-store");
  next();
});
app.get("/api/health/live", (_req, res) => {
  return res.status(200).json({ success: true, message: "API available" });
});
app.get("/api/health/ready", async (_req, res) => {
  try {
    await checkApplicationSchema();
    return res.status(200).json({ success: true, message: "API ready" });
  } catch {
    return res.status(503).json({ success: false, message: "API not ready" });
  }
});
app.get("/api/health/db", async (_req, res) => {
  try {
    await checkDatabaseConnection();
    return res.status(200).json({
      success: true,
      message: "Blu-Mark API is running and Database connected",
      database: "connected",
    });
  } catch {
    return res.status(503).json({
      success: false,
      message: "Database connection failed",
      database: "disconnected",
    });
  }
});
app.use("/api/v1/auth", authRoutes);
app.use("/api/v1/student", studentRoutes);
app.use("/api/v1/teacher", teacherRoutes);

app.use("/api/v1/admin", adminRoutes);
app.use("/api/v1/admin", academicRoutes);
app.use("/api/v1/admin", timetableRoutes);
app.use("/api/v1/admin", userRoutes);
app.use("/api/v1/admin", deviceRoutes);
app.use("/api/v1/admin", notificationRoutes);

if (process.env.NODE_ENV !== "production" && process.env.SWAGGER_ENABLED !== "false") {
  app.get("/api/docs.json", (_req, res) => res.json(openApi));
  app.use("/api/docs", swaggerUi.serve, swaggerUi.setup(openApi));
}
app.use(notFound);
app.use(errorHandler);
export default app;
