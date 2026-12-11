# BluMark

BluMark is a college attendance system with separate Student and Teacher Android apps, an Institution Admin website, and a shared API. Teachers can start a Bluetooth Low Energy (BLE) attendance session, receive check-ins from nearby students, and save the final roster to the server.

## Project structure

| Directory | Stack | Purpose |
| --- | --- | --- |
| [`backend/`](backend/) | Node.js, Express, Prisma, PostgreSQL | JWT authentication, institution-scoped APIs, and attendance storage |
| [`admin/`](admin/) | React, Vite, Tailwind CSS | Web portal for institution admins to manage users and academic records and review attendance sessions |
| [`mobile/`](mobile/) | Flutter, Dart, native Android BLE | Separate Student and Teacher Android apps from one Flutter project |

## Run locally

You’ll need Git, Node.js 24 with npm, a PostgreSQL database, and Flutter with Dart 3.11.4 or later (compatible with the project’s Dart 3 SDK constraint), the Android SDK, and JDK 17 for Android development. Use two BLE-capable Android phones to test Bluetooth attendance.

```bash
git clone https://github.com/Shunya-karan/BluMark.git
cd BluMark
```

### 1. Start the backend

From the repo root:

```bash
cd backend
npm ci
cp .env.example .env
node -e "console.log(require('node:crypto').randomBytes(48).toString('base64url'))"
```

On Windows PowerShell, use `Copy-Item .env.example .env` instead of `cp .env.example .env`. Edit `backend/.env` using these settings from [the example file](backend/.env.example):

- `DATABASE_URL`: use a PostgreSQL connection string for your local development database. If you need a separate direct connection for migrations, set `DIRECT_URL`; [Prisma’s config](backend/prisma7.config.ts) uses it in preference to `DATABASE_URL`.
- `JWT_ACCESS_SECRET`: paste the freshly generated secret.
- `FRONTEND_URL`: set it to `http://localhost:5173` for the Vite dev server. If Vite starts on a different port, use the origin it prints.
- Keep `NODE_ENV=development` and `PORT=5000` for these examples. Configure SMTP if you’re testing email delivery and AWS S3 if you’re testing study material uploads. Never commit your `.env` file.

Then run, still in `backend/`:

```bash
npx prisma migrate deploy --config prisma7.config.ts
npx prisma generate --config prisma7.config.ts
npm run dev
```

- Database health check: [`http://localhost:5000/api/health/db`](http://localhost:5000/api/health/db)
- Swagger UI: [`http://localhost:5000/api/docs`](http://localhost:5000/api/docs)

For a fresh local demo database, you can optionally run `node prisma/seed.js` from another terminal in `backend/` after applying migrations and generating the client. The script prints demo accounts and a temporary password; change it at first sign-in.

> **The seed script deletes existing application data.** Run it only against a new, disposable local database. Check both `DATABASE_URL` and `DIRECT_URL` before you run the setup.

### 2. Start the admin website

In a new terminal, from the repo root:

```bash
cd admin
npm ci
cp .env.example .env
```

Set `VITE_API_BASE_URL=http://localhost:5000/api/v1` in `admin/.env`, then run `npm run dev`. Open the URL Vite prints and sign in with an `INSTITUTION_ADMIN` account. To create a production web build, run `npm run build` from `admin/`.

### 3. Run the Android apps

From the repo root:

```bash
cd mobile
flutter pub get
flutter devices
```

Run the appropriate command for each role. These examples target the local backend from an Android emulator:

```bash
flutter run --flavor student -t lib/main_student.dart --dart-define=API_BASE_URL=http://10.0.2.2:5000
flutter run --flavor teacher -t lib/main_teacher.dart --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

On physical phones, replace `10.0.2.2` with your development computer’s LAN IP, put the phones and computer on the same network, and add `-d <device-id>` if Flutter lists multiple devices. The mobile URL is the server origin, **without** `/api/v1`.

To build separate APKs from `mobile/`:

```bash
flutter build apk --flavor student -t lib/main_student.dart
flutter build apk --flavor teacher -t lib/main_teacher.dart
```

The APKs are written to `mobile/build/app/outputs/flutter-apk/`. Release builds use the hosted API configured in [`app_config.dart`](mobile/lib/core/config/app_config.dart); `API_BASE_URL` overrides it only outside release mode. The current release build uses debug signing, so configure release signing before distributing through an app store.

## Try a Bluetooth attendance session

1. Sign in to both apps while connected to the API. Use a teacher and a student assigned to the same class.
2. On the teacher phone, start an attendance session. Keep that phone connected to the API.
3. Allow Bluetooth permissions on both phones. On the student phone, open **Nearby Sessions** and submit attendance. To test the offline check-in, switch off Wi-Fi and mobile data after signing in, but leave Bluetooth on.
4. Confirm the student is marked present on the teacher phone, then tap **Save Attendance**. Check the saved session in the admin website.

Bluetooth handles the nearby check-in. Signing in and saving attendance still require access to the API.

## Developer docs

See [the documentation index](docs/README.md) for deployment, attendance recovery, and the release hardening status.

## Tests

Run `npm test` from `backend/`. Run `flutter analyze` from `mobile/` to check the Dart code.
