import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig(({ mode }) => {
  const { VITE_API_BASE_URL } = loadEnv(mode, process.cwd());
  const upstream = new URL(
    VITE_API_BASE_URL?.startsWith("http") ? VITE_API_BASE_URL : "http://localhost:5000",
  );

  return {
    plugins: [react()],
    server: {
      proxy: {
        "/api": {
          target: upstream.origin,
          changeOrigin: true,
          configure(proxy) {
            proxy.on("proxyReq", (proxyRequest, request) => {
              const origin = request.headers.origin;
              const scheme = request.socket.encrypted ? "https" : "http";
              if (origin === scheme + "://" + request.headers.host) {
                proxyRequest.setHeader("Origin", upstream.origin);
              }
            });
          },
        },
      },
    },
  };
});
