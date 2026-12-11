import feePaths from "../modules/fees/fee.swagger.js";
import { correctionPaths } from "../modules/attendanceCorrections/correction.swagger.js";

import authOpenApi from "../modules/auth/auth.swagger.js";
import studentOpenApi from "../modules/students/student.swagger.js";
import teacherOpenApi from "../modules/teachers/teacher.swagger.js";
import adminOpenApi from "../modules/admin/admin.swagger.js";
import academicOpenApi from "../modules/admin/academics/academic.swagger.js";
import userOpenApi from "../modules/admin/users/user.swagger.js";
import deviceOpenApi from "../modules/admin/devices/device.swagger.js";
import notificationOpenApi from "../modules/admin/notifications/notification.swagger.js";

export default {
  ...authOpenApi,

  info: {
    ...authOpenApi.info,
    title: "Blu-Mark API",
  },

  tags: [
    ...authOpenApi.tags,
    { name: "Fees" },
    ...studentOpenApi.tags,
    ...teacherOpenApi.tags,
    ...adminOpenApi.tags,
    ...academicOpenApi.tags,
    ...userOpenApi.tags,
    ...notificationOpenApi.tags,


  ],

  paths: {
    ...authOpenApi.paths,
    ...studentOpenApi.paths,
    ...teacherOpenApi.paths,
    "/api/v1/teacher/attendance/risk": { get: {
      tags: ["Teacher"], summary: "List assigned attendance risk and student insights",
      security: [{ bearerAuth: [] }],
      parameters: ["classId", "subjectId", "studentId", "period", "from", "to", "kind", "risk", "search", "sort", "page"]
        .map(name => ({ name, in: "query", schema: { type: name === "page" ? "integer" : "string" } })),
      responses: { 200: { description: "Paginated risk rows, assigned options and unique student totals" }, 404: { description: "Assignment not available" } },
    } },
    "/api/v1/teacher/attendance/risk/warnings": { post: {
      tags: ["Teacher"], summary: "Send rate-limited warnings to eligible assigned students",
      security: [{ bearerAuth: [] }],
      requestBody: { required: true, content: { "application/json": { schema: {
        type: "object", required: ["targets"], properties: { targets: { type: "array", minItems: 1, maxItems: 20, items: {
          type: "object", required: ["assignmentId", "studentId"], properties: {
            assignmentId: { type: "string", format: "uuid" }, studentId: { type: "string", format: "uuid" },
          },
        } } },
      } } } },
      responses: { 200: { description: "Number of warnings sent" }, 422: { description: "Ineligible targets" } },
    } },
    ...Object.fromEntries(["options", "preview", "download"].map(action => [
      "/api/v1/teacher/attendance/reports/" + action, { get: {
        tags: ["Teacher"], summary: "Attendance report " + action,
        ...(action === "options" ? {} : {
          description: "Student reports require studentId. Individual session reports require sessionId.",
        }),
        security: [{ bearerAuth: [] }],
        parameters: (action === "options" ? ["assignmentId"] :
          ["assignmentId", "type", "from", "to", "sessionId", "studentId", "kind", "status", "format"])
          .map(name => ({ name, in: "query", required: action !== "options" &&
            ["assignmentId", "type", "from", "to"].includes(name), schema: { type: "string" } })),
        responses: { 200: { description: "Scoped report data or XLSX/PDF download" }, 404: { description: "Assignment not available" } },
      } },
    ])),
    ...adminOpenApi.paths,
    ...correctionPaths,
    ...feePaths,
    ...academicOpenApi.paths,
    ...userOpenApi.paths,
    ...deviceOpenApi.paths,
    ...notificationOpenApi.paths,

  },

  components: {
    ...authOpenApi.components,

    schemas: {
      ...authOpenApi.components.schemas,
      ...studentOpenApi.components.schemas,
      ...teacherOpenApi.components.schemas,
      ...adminOpenApi.components.schemas,
      ...academicOpenApi.components.schemas,
      ...userOpenApi.components.schemas,
      ...deviceOpenApi.components.schemas,
      ...notificationOpenApi.components.schemas,

    },
  },
};
