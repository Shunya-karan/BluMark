import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig(({ mode }) => {
  const config = { ...loadEnv(mode, process.cwd()), ...process.env };
  const { VITE_APP_ENV, VITE_API_BASE_URL, VITE_PRODUCTION_API_ORIGIN } = config;
  if (!["development", "staging", "production"].includes(VITE_APP_ENV)) {
    throw new Error("Set VITE_APP_ENV to development, staging, or production.");
  }
  const upstream = new URL(VITE_API_BASE_URL);
  const local = ["localhost", "127.0.0.1", "[::1]"].includes(upstream.hostname);
  if (upstream.username || upstream.password || upstream.search || upstream.hash ||
      upstream.pathname !== "/api/v1" || (upstream.protocol !== "https:" &&
        !(VITE_APP_ENV === "development" && local && upstream.protocol === "http:"))) {
    throw new Error("VITE_API_BASE_URL must be an HTTPS URL ending in /api/v1 (local HTTP allowed in development).");
  }
  if (VITE_PRODUCTION_API_ORIGIN) {
    const production = new URL(VITE_PRODUCTION_API_ORIGIN);
    if (production.protocol !== "https:" || production.username || production.password ||
        production.pathname !== "/" || production.search || production.hash) {
      throw new Error("VITE_PRODUCTION_API_ORIGIN must be an HTTPS origin.");
    }
    if (VITE_APP_ENV !== "production" && production.origin === upstream.origin) {
      throw new Error("A nonproduction build cannot use the production API.");
    }
  }

  return {
    plugins: [
      react(),
      {
        name: "local-api-origin",
        configureServer(server) {
          server.middlewares.use("/api", (request, response, next) => {
            const { origin, host } = request.headers;
            const fetchSite = request.headers["sec-fetch-site"];
            const scheme = request.socket.encrypted ? "https" : "http";
            if (
              (origin && origin !== scheme + "://" + host) ||
              (fetchSite && !["same-origin", "none"].includes(fetchSite))
            ) {
              response.writeHead(403, { "Content-Type": "application/json" });
              response.end(
                JSON.stringify({ message: "Origin is not allowed by the local API proxy" })
              );
              return;
            }
            next();
          });
        },
      },
    ],
    server: {
      proxy: {
        "/api": {
          target: upstream.origin,
          changeOrigin: true,
          configure(proxy) {
            // The local middleware has already checked the browser origin.
            proxy.on("proxyReq", (proxyRequest) => proxyRequest.removeHeader("Origin"));
          },
        },
      },
    },
  };
});
