import api from "./api";

const cleanParams = (params = {}) =>
  Object.fromEntries(
    Object.entries(params).filter(
      ([, value]) => value !== undefined && value !== null && value !== ""
    )
  );

export const feeService = {
  dashboard: (params = {}, options = {}) =>
    api.get("/admin/fees/dashboard", { params: cleanParams(params), ...options }),

  categories: (options = {}) => api.get("/admin/fees/categories", options),
  createCategory: (payload) => api.post("/admin/fees/categories", payload),

  structures: (params = {}, options = {}) =>
    api.get("/admin/fees/structures", { params: cleanParams(params), ...options }),
  structure: (id, options = {}) => api.get(`/admin/fees/structures/${id}`, options),
  structureStudents: (id, params = {}, options = {}) =>
    api.get(`/admin/fees/structures/${id}/students`, { params: cleanParams(params), ...options }),
  createStructure: (payload) => api.post("/admin/fees/structures", payload),
  publishStructure: (id) => api.post(`/admin/fees/structures/${id}/publish`, {}),

  previewAssignment: (payload) => api.post("/admin/fees/assignments/preview", payload),
  assignFees: (payload) => api.post("/admin/fees/assignments", payload),

  assignments: (params = {}, options = {}) =>
    api.get("/admin/fees/assignments", { params: cleanParams(params), ...options }),
  assignment: (id, options = {}) => api.get(`/admin/fees/assignments/${id}`, options),
  sendReminder: (assignmentId) => api.post(`/admin/fees/assignments/${assignmentId}/reminder`, {}),

  students: (params = {}, options = {}) =>
    api.get("/admin/fees/students", { params: cleanParams(params), ...options }),
  student: (studentId, params = {}, options = {}) =>
    api.get(`/admin/fees/students/${studentId}`, { params: cleanParams(params), ...options }),

  payments: (params = {}, options = {}) =>
    api.get("/admin/fees/payments", { params: cleanParams(params), ...options }),
  payment: (id, options = {}) => api.get(`/admin/fees/payments/${id}`, options),
  recordPayment: (payload) => api.post("/admin/fees/payments", payload),
  confirmPayment: (id) => api.post(`/admin/fees/payments/${id}/confirm`, {}),
  reversePayment: (id, reason) => api.post(`/admin/fees/payments/${id}/reverse`, { reason }),

  adjustFees: (payload) => api.post("/admin/fees/adjustments", payload),

  outstanding: (params = {}, options = {}) =>
    api.get("/admin/fees/outstanding", { params: cleanParams(params), ...options }),
  receipts: (params = {}, options = {}) =>
    api.get("/admin/fees/receipts", { params: cleanParams(params), ...options }),
  downloadReceipt: (id) => api.get(`/admin/fees/receipts/${id}/download`, { responseType: "blob" }),

  reminders: (params = {}, options = {}) =>
    api.get("/admin/fees/reminders", { params: cleanParams(params), ...options }),

  reports: (params = {}, options = {}) =>
    api.get("/admin/fees/reports", { params: cleanParams(params), ...options }),
  downloadReport: (params = {}) =>
    api.get("/admin/fees/reports/download", { params: cleanParams(params), responseType: "blob" }),
};
