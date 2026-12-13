import api from "./api";
export const studentService = {
  list: (params) => api.get("/admin/students", { params }),
  get: (id) => api.get(`/admin/students/${id}`),
  update: (id, payload) => api.patch(`/admin/students/${id}`, payload),
  enrollment: (id) => api.get(`/admin/students/${id}/enrollment`),
  assignEnrollment: (id, classId) => api.put(`/admin/students/${id}/enrollment`, { classId }),
  setStatus: (id, isActive) => api.patch(`/admin/${id}/status`, { isActive }),
  provision: (payload) => api.post("/auth/provision-user", payload),
  provisionBulk: (users, classId) => api.post("/auth/provision-users", { users, classId }),
};
