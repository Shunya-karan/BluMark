import axios from "axios";

const api = axios.create({
  baseURL: import.meta.env.DEV ? "/api/v1" : import.meta.env.VITE_API_BASE_URL || "/api/v1",
  headers: { "X-Auth-Transport": "cookie" },
  withCredentials: true,
});

let pendingRefresh;
let refreshedVersion = 0;

async function refreshBrowserSession() {
  const refresh = () => api.post("/auth/refresh", {}, { skipAuthRefresh: true });
  if (!navigator.locks) return refresh();

  return navigator.locks.request("bluemark-admin-session", async () => {
    // Another tab may have rotated the shared cookies while this one waited.
    try {
      await api.get("/auth/me", { skipAuthRefresh: true });
    } catch (error) {
      if (error.response?.status !== 401) throw error;
      await refresh();
    }
  });
}

api.interceptors.request.use((config) => {
  config.authVersion = refreshedVersion;
  return config;
});

api.interceptors.response.use(
  (response) => response.data,
  async (error) => {
    const request = error.config;
    if (error.response?.status !== 401 || !request || request.skipAuthRefresh) {
      throw error;
    }
    if (request.authRetried) {
      window.dispatchEvent(new Event("bluemark:unauthorized"));
      throw error;
    }

    try {
      if (request.authVersion === refreshedVersion) {
        pendingRefresh ??= refreshBrowserSession()
          .then(() => { refreshedVersion += 1; })
          .finally(() => { pendingRefresh = undefined; });
        await pendingRefresh;
      }
    } catch (refreshError) {
      if ([401, 403].includes(refreshError.response?.status)) {
        window.dispatchEvent(new Event("bluemark:unauthorized"));
      }
      throw refreshError;
    }

    // A 401 from authentication occurs before the route handler processes the request.
    return api({ ...request, authRetried: true });
  },
);

export const errorMessage = (error) =>
  error?.response?.data?.message || error?.message || "Something went wrong. Please try again.";

export default api;
