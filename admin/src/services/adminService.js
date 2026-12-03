import api from "./api";
export const adminService = {
  profile: () => api.get("/admin/profile"),
  updateProfile: (payload) => api.patch("/admin/profile", payload),
  departments: {
    list: (params) => api.get("/admin/departments", { params }),
    create: (p) => api.post("/admin/departments", p),
    update: (id, p) => api.patch(`/admin/departments/${id}`, p),
  },
  classes: {
    list: (params) => api.get("/admin/classes", { params }),
    create: (p) => api.post("/admin/classes", p),
    update: (id, p) => api.patch(`/admin/classes/${id}`, p),
  },
  subjects: {
    list: (params) => api.get("/admin/subjects", { params }),
    create: (p) => api.post("/admin/subjects", p),
    update: (id, p) => api.patch(`/admin/subjects/${id}`, p),
  },
  assignments: {
    list: (params) => api.get("/admin/assignments", { params }),
    create: (p) => api.post("/admin/assignments", p),
    reassign: (id, p) => api.patch(`/admin/assignments/${id}/teacher`, p),
  },
  timetable: {
    list: (classId) => api.get("/admin/timetable", { params: { classId } }),
    create: (body) => api.post("/admin/timetable", body),
    createBulk: (body) => api.post("/admin/timetable/bulk", body),
    update: (id, body) => api.patch(`/admin/timetable/${id}`, body),
  },
  notifications: {
    list: (params) => api.get("/admin/notifications", { params }),
    stats: () => api.get("/admin/notifications/stats"),
    send: (p) => api.post("/admin/notifications", p),
  },
  devices: {
    list: (params) => api.get("/admin/devices", { params }),
    get: (id) => api.get(`/admin/devices/${id}`),
    approve: (id) => api.patch(`/admin/devices/${id}/approve`),
    reject: (id, p) => api.patch(`/admin/devices/${id}/reject`, p),
    release: (id, body) => api.patch(`/admin/devices/${id}/release`, body),
    reactivate: (id) => api.patch(`/admin/devices/${id}/reactivate`),
    revoke: (id, p) => api.patch(`/admin/devices/${id}/revoke`, p),
  },
  replacements: {
    list: (params) => api.get("/admin/device-replacement-requests", { params }),
    get: (id) => api.get(`/admin/device-replacement-requests/${id}`),
    approve: (id) => api.patch(`/admin/device-replacement-requests/${id}/approve`),
    reject: (id, body) => api.patch(`/admin/device-replacement-requests/${id}/reject`, body),
  },
  attendance: {
    sessions: (params) => api.get("/admin/attendance/sessions", { params }),
    sessionDetails: (id) => api.get(`/admin/attendance/sessions/${id}`),
  },
};
