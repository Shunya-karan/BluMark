import "dotenv/config";
import app from "./app.js";
import { disconnectDatabase } from "./repositories/database.repository.js";
import { assertJwtConfig } from "./config/jwt.js";
import { assertEmailConfigured } from "./config/email.js";
import { getFrontendOrigins } from "./config/frontend.js";
import { readDeployment } from "./config/deployment.js";

if (!process.env.DATABASE_URL) throw new Error("Missing DATABASE_URL.");
assertJwtConfig();
const deployment = readDeployment();
const frontendOrigins = getFrontendOrigins();
if (deployment.requireHttps) {
  if (frontendOrigins.some((origin) => !origin.startsWith("https://"))) {
    throw new Error("FRONTEND_URL must contain HTTPS origins for this deployment.");
  }
  try {
    assertEmailConfigured();
  } catch {
    throw new Error("Hosted email requires EMAIL_PROVIDER=gmail and valid GMAIL_CLIENT_ID, GMAIL_CLIENT_SECRET, GMAIL_REFRESH_TOKEN and GMAIL_SENDER_EMAIL settings.");
  }
}

const PORT = process.env.PORT || 5000;
const server = app.listen(PORT,'0.0.0.0', () =>
  console.log(`Blu-Mark API running on port ${PORT}`),
);
server.on("error", (error) => {
  console.error("Server startup/runtime error:", error.code || "SERVER_ERROR");
  process.exitCode = 1;
});
let shuttingDown = false;
function shutdown(signal) {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(`${signal} received. Shutting down Blu-Mark API...`);
  server.close(async (error) => {
    try {
      await disconnectDatabase();
    } catch {
      process.exitCode = 1;
    }
    if (error) process.exitCode = 1;
    process.exit();
  });
}
process.on("SIGINT", () => shutdown("SIGINT"));
process.on("SIGTERM", () => shutdown("SIGTERM"));

