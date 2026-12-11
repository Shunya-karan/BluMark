const uuidParam = { name: "id", in: "path", required: true, schema: { type: "string", format: "uuid" } };
const paths = {};
function add(role, path, method, summary, success = 200, request, parameters = []) {
  const uri = "/api/v1/" + role + "/fees" + path;
  paths[uri] ??= {};
  paths[uri][method] = {
    tags: ["Fees"], summary, security: [{ bearerAuth: [] }],
    parameters: [...(path.includes("{id}") ? [uuidParam] : []), ...parameters],
    ...(request && { requestBody: { required: true, content: { "application/json": { schema: request } } } }),
    responses: {
      [success]: { description: path.endsWith("download") ? "Authorized file download" : "Fee operation succeeded" },
      400: { description: "Invalid parameters" },
      401: { description: "Authentication required" },
      403: { description: "Role is not authorized" },
      404: { description: "The scoped resource is unavailable" },
      409: { description: "Conflicting financial state" },
    },
  };
}

const string = { type: "string" };
const uuid = { ...string, format: "uuid" };
const date = { ...string, format: "date" };
const amount = { type: "integer", minimum: 1, maximum: 2147483647, description: "Amount in integer minor units (paise for INR)" };
const query = (name, schema, required = false) => ({ name, in: "query", required, schema });
const object = (properties, required = Object.keys(properties)) => ({ type: "object", properties, required, additionalProperties: false });
const array = (items, maxItems) => ({ type: "array", items, minItems: 1, maxItems });
const paymentMethods = { ...string, enum: ["CASH", "UPI", "BANK_TRANSFER", "CHEQUE", "DEMAND_DRAFT", "OTHER"] };
const paymentStatuses = { ...string, enum: ["PENDING_CLEARANCE", "CONFIRMED", "REVERSED"] };
const assignment = object({ structureId: uuid, studentIds: array(uuid, 100) });
const accountFilters = [query("academicYear", string), query("page", { type: "integer", minimum: 1 })];
const reportFilters = [
  query("from", date, true), query("to", date, true), query("classId", uuid), query("studentId", uuid), query("academicYear", string),
  query("method", paymentMethods), query("status", paymentStatuses), query("format", { ...string, enum: ["pdf", "xlsx"] }),
];

add("admin", "/dashboard", "get", "Fees totals and unique student counts", 200, null, [query("academicYear", string), query("classId", uuid)]);
add("admin", "/categories", "get", "List fee categories");
add("admin", "/categories", "post", "Create a fee category", 201, object({ name: string, code: string }));
add("admin", "/structures", "get", "List fee structures");
add("admin", "/structures", "post", "Create a draft fee structure", 201, object({
  classId: uuid, name: string, description: string, effectiveOn: date,
  items: array(object({ categoryId: uuid, label: string, amountMinor: amount, mandatory: { type: "boolean" } },
    ["categoryId", "label", "amountMinor"]), 25),
  schedule: array(object({ label: string, dueOn: date, amountMinor: amount }), 24),
}, ["classId", "name", "effectiveOn", "items", "schedule"]));
add("admin", "/structures/{id}/publish", "post", "Publish a draft fee structure");
add("admin", "/assignments", "get", "List student fee assignments", 200, null, [...accountFilters, query("studentId", uuid)]);
add("admin", "/assignments", "post", "Assign fees to selected students", 201, assignment);
add("admin", "/assignments/preview", "post", "Preview eligibility and amounts before assigning fees", 200, assignment);
add("admin", "/assignments/{id}", "get", "Read an assignment and its current balances");
add("admin", "/assignments/{id}/reminder", "post", "Send a deduplicated in-app reminder", 201, object({}));
add("admin", "/payments", "post", "Record an external payment using an idempotency key", 201, object({
  assignmentId: uuid, idempotencyKey: uuid, amountMinor: amount, paidOn: date, method: paymentMethods,
  reference: string, remarks: string,
  allocations: array(object({ installmentId: uuid, amountMinor: amount }), 24),
}, ["assignmentId", "idempotencyKey", "amountMinor", "paidOn", "method", "allocations"]));
add("admin", "/payments/{id}/confirm", "post", "Confirm cheque clearance", 200, object({}));
add("admin", "/payments/{id}/reverse", "post", "Reverse a payment with a reason", 200, object({ reason: string }));
add("admin", "/adjustments", "post", "Approve a concession or additional charge", 201, object({
  assignmentId: uuid, installmentId: uuid, amountMinor: amount, reason: string,
  kind: { ...string, enum: ["SCHOLARSHIP", "DISCOUNT", "CONCESSION", "WAIVER", "CHARGE"] },
}));
add("admin", "/reports", "get", "Preview fee collections", 200, null, reportFilters);
add("admin", "/reports/download", "get", "Download fee collections as PDF or XLSX", 200, null, reportFilters);
add("admin", "/receipts/{id}/download", "get", "Download an institution receipt");
add("student", "/overview", "get", "List the authenticated student's fee assignments", 200, null, accountFilters);
add("student", "/assignments/{id}", "get", "Read the authenticated student's fee balance and payment history");
add("student", "/receipts/{id}/download", "get", "Download the authenticated student's receipt");

export default paths;
