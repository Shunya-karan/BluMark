const statuses = ["PENDING", "APPROVED", "REJECTED", "CANCELLED"];
const id = { name: "id", in: "path", required: true, schema: { type: "string", format: "uuid" } };
const query = (name, schema) => ({ name, in: "query", schema });
const payload = (properties, required) => ({
  required: true, content: { "application/json": { schema: {
    type: "object", additionalProperties: false, properties, required,
  } } },
});
const text = (minLength) => ({ type: "string", minLength, maxLength: 1000 });
const operation = (role, summary, options = {}, success = 200) => ({
  tags: [role], summary, security: [{ bearerAuth: [] }], ...options,
  responses: {
    [success]: { description: "Success" },
    400: { description: "Invalid input" },
    401: { description: "Authentication required" },
    403: { description: "Role not permitted" },
    404: { description: "Resource unavailable to this user" },
    409: { description: "Duplicate request, finalized decision or changed attendance" },
    422: { description: "Session or status is ineligible" },
    429: { description: "Submission rate limit exceeded" },
  },
});
function list(role) {
  return operation(role, "List attendance correction requests with status counts", { parameters: [
    query("page", { type: "integer", minimum: 1, maximum: 10000 }),
    query("limit", { type: "integer", minimum: 1, maximum: 50 }),
    query("status", { type: "string", enum: statuses }),
    query("subjectId", { type: "string", format: "uuid" }),
    query("from", { type: "string", format: "date-time" }),
    query("to", { type: "string", format: "date-time" }),
    query("search", { type: "string", maxLength: 80 }),
  ] });
}
const student = "/api/v1/student/attendance/correction-requests";
const teacher = "/api/v1/teacher/attendance/correction-requests";

export const correctionPaths = {
  [student]: {
    get: list("Student"),
    post: operation("Student", "Submit an attendance correction for an eligible session", {
      requestBody: payload({
        sessionId: { type: "string", format: "uuid" },
        requestedStatus: { type: "string", enum: ["PRESENT", "LATE", "EXCUSED", "ABSENT"] },
        reason: text(15),
      }, ["sessionId", "requestedStatus", "reason"]),
    }, 201),
  },
  [student + "/{id}"]: { get: operation("Student", "Get an owned correction request", { parameters: [id] }) },
  [student + "/{id}/cancel"]: { patch: operation("Student", "Cancel an owned pending correction request", { parameters: [id] }) },
  [teacher]: { get: list("Teacher") },
  [teacher + "/{id}"]: { get: operation("Teacher", "Get a request for an owned session", { parameters: [id] }) },
  [teacher + "/{id}/review"]: { patch: operation("Teacher", "Approve or reject a pending request for an owned session", {
    parameters: [id], requestBody: payload({
      decision: { type: "string", enum: ["APPROVED", "REJECTED"] }, reviewerRemarks: text(5),
    }, ["decision", "reviewerRemarks"]),
  }) },
  "/api/v1/admin/attendance/correction-policy": { patch: operation("Admin", "Set the attendance correction submission policy", {
    requestBody: payload({
      attendanceCorrectionDays: { type: "integer", minimum: 1, maximum: 90, nullable: true },
      attendanceCorrectionAllowExpired: { type: "boolean", nullable: true },
    }),
  }) },
};
