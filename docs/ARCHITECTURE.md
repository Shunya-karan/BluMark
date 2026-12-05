# Architecture

BluMark has three main parts:

1. `admin/`: React and Vite website used by institution administrators.
2. `mobile/`: one Flutter codebase with separate student and teacher app entry points and Android Bluetooth integration.
3. `backend/`: Express API with Prisma and PostgreSQL. It handles authentication, institution-scoped operations, and attendance records.

The teacher starts a session using the backend. A nearby student can check in over Bluetooth; the teacher app then saves attendance through the API. Authentication and synchronization require network access. Verify actual behavior on two devices before relying on offline operation.

The backend email service uses Gmail's HTTPS API for credential emails. Google OAuth credentials belong in server-side environment variables, not in the repository.

This is a high-level map based on the repository README and inspected authentication code; detailed BLE, device approval, and reporting flows still need a code-level audit.
