import api from "./api";
export const authService = {
  login: (payload) => api.post("/auth/login", payload, { skipAuthRefresh: true }),
  resendCredentials: (id) => api.post(`/auth/provision-user/${id}/resend-credentials`),
  me: () => api.get("/auth/me"),
  logout: () => api.post("/auth/logout"),
  changePassword: (payload) => api.post("/auth/change-password", payload),
};
