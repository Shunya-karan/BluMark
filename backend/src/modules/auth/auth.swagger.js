
const ref = (name) => ({
  $ref: `#/components/schemas/${name}`,
});

const jsonBody = (schema) => ({
  required: true,
  content: {
    "application/json": {
      schema: ref(schema),
    },
  },
});

const jsonResponse = (description, schema = "ApiResponse") => ({
  description,
  content: {
    "application/json": {
      schema: ref(schema),
    },
  },
});

const errors = {
  400: jsonResponse("Bad request", "ApiError"),
  401: jsonResponse("Unauthorized", "ApiError"),
  403: jsonResponse("Forbidden", "ApiError"),
  500: jsonResponse("Internal server error", "ApiError"),
};

const protectedErrors = {
  ...errors,
  401: jsonResponse("Missing or invalid access token", "ApiError"),
};

export const authOpenApi = {
  openapi: "3.0.3",

  info: {
    title: "Blu-Mark Authentication API",
    version: "1.0.0",
    description:
      "Blu-Mark JWT authentication with Argon2id credentials and PostgreSQL-backed sessions.",
  },

  servers: [
    {
      url: "/",
      description: "Current server",
    },
  ],

  tags: [
    {
      name: "Authentication",
      description: "Login, sessions, and password management",
    },
  ],

  paths: {
    "/api/v1/auth/login": {
      post: {
        tags: ["Authentication"],
        summary: "Login",
        description: "Authenticate using email and password.",

        requestBody: jsonBody("LoginRequest"),

        responses: {
          200: jsonResponse("Login successful", "AuthSession"),
          401: jsonResponse("Invalid credentials", "ApiError"),
          403: jsonResponse("Account is inactive", "ApiError"),
          429: jsonResponse("Too many requests", "ApiError"),
        },
      },
    },

    "/api/v1/auth/request-device-replacement": {
      post: {
        tags: ["Authentication"],
        summary: "Request a replacement device without signing in",
        requestBody: jsonBody("DeviceReplacementAtLoginRequest"),
        responses: {
          201: jsonResponse("Replacement request submitted"),
          409: jsonResponse("Replacement conflicts with an existing device or request", "ApiError"),
          ...errors,
        },
      },
    },

    "/api/v1/auth/me": {
      get: {
        tags: ["Authentication"],
        summary: "Get current user",
        security: [{ bearerAuth: [] }],

        responses: {
          200: jsonResponse("User profile", "UserProfile"),
          ...protectedErrors,
        },
      },
    },

    "/api/v1/auth/refresh": {
      post: {
        tags: ["Authentication"],
        summary: "Refresh session",

        requestBody: jsonBody("RefreshRequest"),

        responses: {
          200: jsonResponse("Session refreshed", "AuthSession"),
          401: jsonResponse("Invalid refresh token", "ApiError"),
          400: jsonResponse("Invalid request", "ApiError"),
        },
      },
    },

    "/api/v1/auth/activation/request": {
      post: {
        tags: ["Authentication"],
        summary: "Request an account activation link",
        requestBody: jsonBody("EmailRequest"),
        responses: { 200: jsonResponse("Generic activation response"), 429: jsonResponse("Too many requests", "ApiError") },
      },
    },

    "/api/v1/auth/activation/complete": {
      post: {
        tags: ["Authentication"],
        summary: "Activate an account and set its first password",
        requestBody: jsonBody("ActivationCompleteRequest"),
        responses: { 200: jsonResponse("Account activated"), 400: jsonResponse("Invalid or expired token", "ApiError") },
      },
    },

    "/api/v1/auth/logout": {
      post: {
        tags: ["Authentication"],
        summary: "Logout",
        security: [{ bearerAuth: [] }],

        responses: {
          200: jsonResponse("Logout successful", "ApiResponse"),
          ...protectedErrors,
        },
      },
    },

    "/api/v1/auth/change-password": {
      post: {
        tags: ["Authentication"],
        summary: "Change password",
        security: [{ bearerAuth: [] }],

        requestBody: jsonBody("ChangePasswordRequest"),

        responses: {
          200: jsonResponse("Password changed", "ApiResponse"),
          ...protectedErrors,
        },
      },
    },

    "/api/v1/auth/forgot-password": {
      post: {
        tags: ["Authentication"],
        summary: "Request password reset",

        requestBody: jsonBody("ForgotPasswordRequest"),

        responses: {
          200: jsonResponse("Reset request accepted", "ApiResponse"),
          400: jsonResponse("Invalid request", "ApiError"),
        },
      },
    },

    "/api/v1/auth/reset-password": {
      post: {
        tags: ["Authentication"],
        summary: "Reset password",

        requestBody: jsonBody("ResetPasswordRequest"),

        responses: {
          200: jsonResponse("Password reset successful", "ApiResponse"),
          400: jsonResponse("Invalid or expired recovery token", "ApiError"),
        },
      },
    },

    "/api/v1/auth/provision-user": {
      post: {
        tags: ["Authentication"],
        summary: "Create teacher or student account",
        description: "Requires institution administrator authorization.",
        security: [{ bearerAuth: [] }],

        requestBody: jsonBody("ProvisionUserRequest"),

        responses: {
          201: jsonResponse("Account created", "ApiResponse"),
          ...protectedErrors,
          409: jsonResponse("Email or identifier already exists", "ApiError"),
        },
      },
    },

    "/api/v1/auth/provision-users": {
      post: {
        tags: ["Authentication"],
        summary: "Provision up to 100 teacher or student accounts",
        description: "Requires an institution administrator. Creates inactive accounts; users receive a temporary password via email.",
        security: [{ bearerAuth: [] }],
        requestBody: jsonBody("ProvisionBulkRequest"),
        responses: { 200: jsonResponse("Per-record provisioning results"), ...protectedErrors },
      },
    },

    "/api/v1/auth/provision-user/{profileId}/resend-credentials": {
      post: {
        tags: ["Authentication"],
        summary: "Resend temporary credentials",
        description: "Requires institution administrator authorization. Resends the temporary password to a provisioned user who hasn't changed it yet.",
        security: [{ bearerAuth: [] }],
        parameters: [
          {
            name: "profileId",
            in: "path",
            required: true,
            schema: { type: "string", format: "uuid" },
          },
        ],
        responses: { 200: jsonResponse("Credentials sent"), ...protectedErrors },
      },
    },
  },

  components: {
    securitySchemes: {
      bearerAuth: {
        type: "http",
        scheme: "bearer",
        bearerFormat: "JWT",
      },
    },

    schemas: {
      ApiError: {
        type: "object",
        properties: {
          success: { type: "boolean", example: false },
          message: { type: "string", example: "Invalid credentials" },
        },
      },

      ApiResponse: {
        type: "object",
        properties: {
          success: { type: "boolean", example: true },
          message: { type: "string" },
          data: {
            type: "object",
            additionalProperties: true,
          },
        },
      },

      DeviceReplacementAtLoginRequest: {
        type: "object",
        additionalProperties: false,
        required: ["email", "password", "deviceIdentifier", "reason"],
        properties: {
          email: { type: "string", format: "email" },
          password: { type: "string", format: "password" },
          deviceIdentifier: { type: "string", minLength: 8, maxLength: 255 },
          reason: { type: "string", minLength: 3, maxLength: 500 },
        },
      },
      LoginRequest: {
        type: "object",
        required: ["email", "password"],
        properties: {
          deviceIdentifier: { type: "string", minLength: 8, maxLength: 255, description: "Required for student devices" },
          email: {
            type: "string",
            format: "email",
            example: "student1@gmail.com",
          },
          password: {
            type: "string",
            format: "password",
            example:"blumark@12345",
            writeOnly: true,
          },
        },
      },

      AuthSession: {
        type: "object",
        properties: {
          success: { type: "boolean", example: true },
          message: { type: "string" },
          data: {
            type: "object",
            properties: {
              accessToken: { type: "string" },
              refreshToken: { type: "string", writeOnly: true },
              tokenType: { type: "string", example: "bearer" },
              expiresIn: { type: "integer" },
              profile: ref("UserProfile"),
            },
          },
        },
      },

      UserProfile: {
        type: "object",
        properties: {
          id: { type: "string", format: "uuid" },
          fullName: { type: "string" },
          email: { type: "string", format: "email" },
          role: {
            type: "string",
            enum: ["INSTITUTION_ADMIN", "TEACHER", "STUDENT"],
          },
          institutionId: { type: "string", format: "uuid" },
          isActive: { type: "boolean" },
        },
      },

      RefreshRequest: {
        type: "object",
        required: ["refreshToken"],
        properties: {
          deviceIdentifier: { type: "string", minLength: 8, maxLength: 255, description: "Required for student devices" },
          refreshToken: { type: "string", writeOnly: true },
        },
      },

      ChangePasswordRequest: {
        type: "object",
        required: ["currentPassword", "newPassword"],
        properties: {
          currentPassword: { type: "string", writeOnly: true },
          newPassword: {
            type: "string",
            minLength: 12,
            maxLength: 128,
            writeOnly: true,
          },
        },
      },

      ForgotPasswordRequest: {
        type: "object",
        required: ["email"],
        properties: {
          email: { type: "string", format: "email" },
        },
      },

      ResetPasswordRequest: {
        type: "object",
        required: ["token", "newPassword"],
        properties: {
          token: { type: "string", writeOnly: true },
          newPassword: {
            type: "string",
            minLength: 12,
            maxLength: 128,
            writeOnly: true,
          },
        },
      },

      ProvisionUserRequest: {
        type: "object",
        required: ["fullName", "email", "role"],
        properties: {
          fullName: { type: "string" },
          email: { type: "string", format: "email" },
          role: {
            type: "string",
            enum: ["TEACHER", "STUDENT"],
          },
          employeeId: { type: "string" },
          studentNumber: { type: "string" },
          departmentId: { type: "string", format: "uuid" },
          phone: { type: "string" },
        },
      },
      EmailRequest: {
        type: "object",
        required: ["email"],
        properties: { email: { type: "string", format: "email" } },
      },
      ActivationCompleteRequest: {
        type: "object",
        required: ["token", "password"],
        properties: {
          token: { type: "string", writeOnly: true },
          password: { type: "string", minLength: 12, maxLength: 128, writeOnly: true },
        },
      },
      ProvisionBulkRequest: {
        type: "object",
        required: ["users"],
        properties: { users: { type: "array", minItems: 1, maxItems: 100, items: ref("ProvisionUserRequest") } },
      },
    },
  },
};

export default authOpenApi;
