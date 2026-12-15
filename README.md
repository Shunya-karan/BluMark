# BluMark

BluMark is a multi-tenant education management system for institutions that track attendance, manage classes, and record student fees. It includes a Student Android app, a Teacher Android app, an Institution Admin website, and a shared REST API. Teachers can run nearby attendance sessions over Bluetooth Low Energy (BLE), then save attendance to the institution’s records.

[User roles](#user-roles-and-features) · [Repository map](#repository-map) · [Local setup](#local-development) · [Android builds](#android-builds-and-signing) · [Deployment](#deployment) · [Verification](#verification)

## User roles and features

| User | App | What they can do |
| --- | --- | --- |
| **Institution Admin** (`INSTITUTION_ADMIN`) | React web portal | Provision and manage students and teachers, change account status, resend setup links, and manage departments, classes, subjects, teaching assignments, enrollments, and timetables. Add students in bulk and assign the batch to a class during creation. |
| **Teacher** (`TEACHER`) | BluMark Teacher for Android | View assigned classes, student rosters, and timetables. Start and close attendance sessions, receive nearby BLE check-ins, mark and edit attendance manually, review correction requests, recover pending check-ins, and export attendance reports. Upload and manage study materials. |
| **Student** (`STUDENT`) | BluMark Student for Android | Register a device, request a replacement, find and join nearby attendance sessions, review attendance history and insights, and request corrections. View academic details, subjects, timetables, study materials, notifications, and personal fee records and receipts. |

The Admin portal also provides an institution dashboard, attendance session and report views, notifications, device approval and replacement workflows, and institution/profile settings. The backend records audit events for supported operations. Parent management appears as an unavailable page because there is no parent role or parent API. [Parent page](admin/src/pages/parents/ParentsPage.jsx)

### Attendance and device management

- Teachers can capture attendance over BLE or mark it manually. Session rosters and attendance records provide a history by class and subject. Reports include attendance trends and low-attendance views.
- Students can view attendance history, calendars, and subject insights. The correction workflow lets a student submit a request for a teacher to review.
- Device registration and replacement are managed through the student app and the Admin portal. Test permissions and BLE compatibility on actual Android phones.
- The optional **verified BLE** path and the teacher’s owner-scoped recovery queue support storing pending check-in evidence for later synchronization. Verified mode requires matching mobile builds, device setup, and backend configuration. Initial sign-in and server synchronization require API access. [Native BLE code](mobile/android/app/src/main/kotlin/com/blumark/blumark/ble) · [Teacher recovery code](mobile/lib/features/teacher/data)

### Fees and reports

- Admins can configure fee categories, structures, and installments, assign fees to students, record and allocate payments, manage adjustments and reversals, review outstanding balances, issue receipts, and send reminders. Students can review their own assignments, installment schedule, payment history, and receipts. This workflow records payments collected by the institution.
- Teacher attendance exports and backend fee reports include spreadsheet output. The Admin attendance report also supports CSV, Excel-compatible XML, and printing. [Fees module](backend/src/modules/fees) · [Admin attendance reports](admin/src/pages/reports/ReportsPage.jsx)

### Accounts, notifications, and study materials

- BluMark manages credentials and JWT sessions in the application. Supabase hosts PostgreSQL in the existing development setup. Browser sessions use cookies, and the mobile apps store their tokens using secure storage.
- Provisioned students and teachers receive an activation link to set their password. The Admin website hosts the public activation (`/auth/activate`) and reset (`/auth/reset-password`) pages. Sending account links and fee reminders requires Gmail API configuration.
- Admins can send notifications. Students and teachers can read notifications in their apps. Teachers can upload study materials to S3, and authorized students can download them.

## Repository map

| File or directory | What it contains |
| --- | --- |
| [`backend/src/server.js`](backend/src/server.js), [`backend/src/app.js`](backend/src/app.js) | API startup, HTTP middleware, health endpoints, and route registration |
| [`backend/src/modules/`](backend/src/modules) | Auth, student, teacher, admin, fees, and attendance correction modules. Most modules group routes, validation, services, and database access. |
| [`backend/src/config/`](backend/src/config), [`backend/src/middleware/`](backend/src/middleware) | Environment validation, Render proxy handling, Prisma, Gmail, AWS, CORS, authentication, authorization, and upload limits |
| [`backend/prisma/schema.prisma`](backend/prisma/schema.prisma), [`backend/prisma/migrations/`](backend/prisma/migrations), [`backend/prisma7.config.ts`](backend/prisma7.config.ts) | PostgreSQL data model, migration history, and Prisma CLI settings |
| [`backend/.env.example`](backend/.env.example), [`backend/package.json`](backend/package.json), [`backend/package-lock.json`](backend/package-lock.json) | Backend configuration template, npm commands, and locked dependencies |
| [`admin/src/App.jsx`](admin/src/App.jsx), [`admin/src/pages/`](admin/src/pages), [`admin/src/services/`](admin/src/services) | React routes, Admin pages, and HTTP client services |
| [`admin/vite.config.js`](admin/vite.config.js), [`admin/.env.example`](admin/.env.example), [`admin/package-lock.json`](admin/package-lock.json) | Vite development proxy, build settings, and locked dependencies |
| [`mobile/lib/main_student.dart`](mobile/lib/main_student.dart), [`mobile/lib/main_teacher.dart`](mobile/lib/main_teacher.dart), [`mobile/lib/app/router.dart`](mobile/lib/app/router.dart) | Android flavor entry points and Flutter navigation |
| [`mobile/lib/features/`](mobile/lib/features), [`mobile/lib/core/`](mobile/lib/core) | Flutter feature screens, repositories, networking, BLE bridge, and secure storage |
| [`mobile/android/app/build.gradle.kts`](mobile/android/app/build.gradle.kts), [`mobile/android/app/src/main/kotlin/`](mobile/android/app/src/main/kotlin) | Android flavors, signing, Kotlin integration, and native BLE code |
| [`mobile/pubspec.yaml`](mobile/pubspec.yaml), [`mobile/pubspec.lock`](mobile/pubspec.lock) | Flutter dependencies, assets, Dart constraint, and locked dependencies |

Local audit notes and detailed handoff documents may be available under `docs/`. That directory is Git-ignored, so a fresh checkout does not include it.

## Local development

Use Git, Node.js 24 with npm, a PostgreSQL database for local development, Flutter with Dart 3.11.4 or later within Dart 3, an Android SDK, and JDK 17 for Android work. The Admin client uses React, Vite, and Tailwind CSS. The mobile apps share one Flutter project and use Kotlin for native BLE.

```bash
git clone https://github.com/Shunya-karan/BluMark.git
cd BluMark
```

### 1. Start the backend

From `backend/`, install dependencies and copy `.env.example` to `.env` (`Copy-Item .env.example .env` in PowerShell).

```bash
npm ci
cp .env.example .env
node -p "require('node:crypto').randomBytes(48).toString('base64url')"
```

Set `APP_ENV=development`, `NODE_ENV=development`, and `PORT=5000`. Set `DATABASE_URL` to a disposable local PostgreSQL database, `JWT_ACCESS_SECRET` to the generated value, and `FRONTEND_URL` to `http://localhost:5173`. If `DIRECT_URL` is set, Prisma CLI uses it ahead of `DATABASE_URL`. Confirm both point to your intended local database before applying migrations. Keep credentials in local environment settings.

```bash
npx prisma migrate deploy --config prisma7.config.ts
npx prisma generate --config prisma7.config.ts
npm run dev
```

Use `/api/health/live` for process liveness, `/api/health/ready` for application readiness, and `/api/health/db` for database connectivity. The backend runs at `http://localhost:5000` in these examples. Swagger UI is available at `/api/docs` in development when enabled. API groups are mounted under `/api/v1/auth`, `/api/v1/admin`, `/api/v1/teacher`, and `/api/v1/student`.

A fresh migration creates the schema. For UI testing, use a nonproduction database with an institution and a provisioned Institution Admin account. The legacy [`seed.js`](backend/prisma/seed.js) is destructive and currently imports a retired email helper. Fresh demo-account setup through that script is pending a seed repair. Never point it at the hosted development database.

### 2. Start the Admin website

From `admin/`, copy `.env.example` to `.env` and use `VITE_APP_ENV=development` and `VITE_API_BASE_URL=http://localhost:5000/api/v1`. Set the backend `FRONTEND_URL` to the actual Vite origin if you use a different port.

```bash
npm ci
npm run dev -- --port 5173 --strictPort
```

Sign in at `http://localhost:5173` with an Institution Admin account. Use `npm run build` to produce the site in `admin/dist/`.

### 3. Run Student and Teacher on Android

From `mobile/`, run `flutter pub get` and `flutter devices`. Choose the correct flavor and entry point. These commands use the Android emulator’s host address.

```bash
flutter run --flavor student -t lib/main_student.dart --dart-define=APP_ENV=development --dart-define=API_BASE_URL=http://10.0.2.2:5000
flutter run --flavor teacher -t lib/main_teacher.dart --dart-define=APP_ENV=development --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

For physical phones, use the HTTPS URL of a reachable development backend and `-d <device-id>` if multiple devices are connected. The Flutter API URL is the server origin, without `/api/v1`. The app allows HTTP only for supported local-development addresses, and Android release builds block cleartext traffic.

### Try a BLE session

1. In the Admin portal, confirm the teacher has a class and subject assignment and the student is enrolled in that class. Complete any pending device registration or approval.
2. Sign in on two BLE-capable Android devices and grant the Bluetooth permissions each phone requests.
3. Start a session on the Teacher app. In the Student app, open **Nearby Sessions**, select the session, and check in.
4. Review the check-in on the Teacher app, save attendance, and confirm the result in the Admin portal. Test interrupted connectivity and recovery separately with matching verified-mode builds.

## Android builds and signing

From `mobile/`, build debug APKs against the local emulator. For testing on physical devices, change `API_BASE_URL` to your HTTPS development API.

```bash
flutter build apk --debug --flavor student -t lib/main_student.dart --dart-define=APP_ENV=development --dart-define=API_BASE_URL=http://10.0.2.2:5000
flutter build apk --debug --flavor teacher -t lib/main_teacher.dart --dart-define=APP_ENV=development --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

For release APKs, provide `BLUMARK_KEYSTORE` (absolute path), `BLUMARK_STORE_PASSWORD`, `BLUMARK_KEY_ALIAS`, and `BLUMARK_KEY_PASSWORD` in the build shell. Keep the keystore outside the repository and reuse the correct signing identity for updates. Release packaging fails when signing configuration is missing. The following commands build release binaries targeting the existing **hosted development** backend.

```bash
flutter build apk --release --flavor student -t lib/main_student.dart --dart-define=APP_ENV=development --dart-define=API_BASE_URL=https://blumark-9uma.onrender.com
flutter build apk --release --flavor teacher -t lib/main_teacher.dart --dart-define=APP_ENV=development --dart-define=API_BASE_URL=https://blumark-9uma.onrender.com
```

APK output is under `mobile/build/app/outputs/flutter-apk/`. Use `apksigner verify --verbose --print-certs <apk>` to check the signature. If a clean checkout lacks the Gradle wrapper scripts or JAR, supply trusted wrapper files that match the version and checksum pinned in [`gradle-wrapper.properties`](mobile/android/gradle/wrapper/gradle-wrapper.properties).

## Deployment

| Component | Configuration |
| --- | --- |
| **Backend on Render** | For the existing development API, use `APP_ENV=development` and `NODE_ENV=production`. If the service can receive only public Render ingress, set `RENDER_PUBLIC_INGRESS_ONLY=true` and leave `TRUSTED_PROXY_ADDRESSES` unset. Otherwise, leave public-ingress mode off and configure verified trusted proxy addresses. Render provides its own runtime variables and port. Start with `npm start`. Use `/api/health/live` for the public-ingress liveness probe. |
| **Database and credentials** | Retain the existing PostgreSQL connection and JWT secret. Set `FRONTEND_URL` to the HTTPS Admin origin first, followed by any additional allowed origins. Hosted startup validates Gmail settings. Keep Gmail OAuth and AWS S3 values in deployment secrets. |
| **Admin static build** | Use `npm ci && npm run build` from `admin/`, with `VITE_APP_ENV` and the HTTPS API URL ending in `/api/v1`. Configure SPA fallback so direct routes such as `/auth/activate` and `/auth/reset-password` open correctly. |
| **Mobile builds** | Choose `APP_ENV=development`, `staging`, or `production` explicitly and set `API_BASE_URL` to the matching environment. Set `PRODUCTION_API_ORIGIN` on nonproduction mobile builds once a separate production API is designated, and use `VITE_PRODUCTION_API_ORIGIN` for the corresponding Admin builds. |

`BLE_VERIFIED_ATTENDANCE_ENABLED` and `BLE_SESSION_SIGNING_KEY_PEM` configure backend verified BLE. Matching Flutter builds use `--dart-define=BLUMARK_VERIFIED_BLE=true`. Keep the signing key in secure deployment configuration. Other runtime settings are listed in the [backend environment example](backend/.env.example) and the [Admin environment example](admin/.env.example).

## Verification

- **Backend:** from `backend/`, validate schema changes with `npx prisma validate --config prisma7.config.ts` against a local configuration.
- **Admin:** from `admin/`, run `npm run build`. In a browser, check sign-in and protected routes, then exercise bulk enrollment, attendance reports, and fees using test accounts.
- **Mobile:** from `mobile/`, run `flutter analyze` and build each Android flavor. Use two physical devices to check BLE, device replacement, and offline recovery.
- **Database:** use disposable PostgreSQL and synthetic accounts in two institutions to verify cross-institution authorization, enrollment rollback, token redemption, attendance duplication, and payment concurrency.
