import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig(({ mode }) => {
  const { VITE_API_BASE_URL } = loadEnv(mode, process.cwd());
  const upstream = new URL(
    VITE_API_BASE_URL?.startsWith("http") ? VITE_API_BASE_URL : "http://localhost:5000"
  );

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
