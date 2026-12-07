# BLE attendance engineering review

## Session lifecycle

The teacher authenticates online and creates a session for a class-subject assignment. The backend looks up the assigned teacher, institution and active class before generating the displayed code (backend/src/modules/teachers/teacher.service.js:666 and :720). The database retains its session UUID and existing unique index on institution and session code. New codes concatenate the stored class code with crypto.randomInt(10000, 100000). Concurrent duplicate inserts use the existing bounded retry. Historic records require no migration.

The teacher opens a GATT server and starts connectable advertising. The student foreground scan parses service data locally and groups by address and session code. The registered device UUID travels in a GATT write. A successful write means the teacher's native service received the request. The Flutter teacher screen checks the approved device against the loaded roster and stages a present mark. Saving uses the authenticated teacher API. See mobile/lib/features/teacher/attendance/screens/active_attendance_screen.dart:145 and backend/src/modules/teachers/teacher.repository.js:1883. The backend checks the live session, teacher, institution, roster and active device ownership in its transaction. Students can send the write without internet after provisioning.

## Radio format

Native sources are under mobile/android/app/src/main/kotlin/com/blumark/blumark/ble/. BleAdvertiser.kt:40 uses medium power, low latency and legacy connectable advertising. Name, manufacturer data and TX-power fields are omitted. The original primary packet used 3 bytes of flags, 18 bytes of service-data overhead (length, type, 128-bit UUID), and 6 ASCII digits, totalling 27 bytes. The former scanner installed a hardware service-data filter before software parsing, obscuring the difference between no radio traffic and no matching advertisements. No affected handset was available to establish whether that filter caused the reported failure.

BleSessionCode.kt encodes the new prefix and suffix. The first byte contains encoding and prefix length. Its high nibble is 8 for UTF-8 or 9 for three-byte Unicode scalar values. The low nibble gives the prefix byte length. Three big-endian suffix bytes precede the prefix. TYCS58321 encodes as hex 84 00 E3 D1 54 59 43 53. The primary service-data field contains up to 10 payload bytes, giving at most 31 bytes including flags. For a longer prefix, remaining bytes use a separate 128-bit service-data UUID in the scan response (at most 18 + 9 bytes). Missing extensions are rejected. Extended advertising is unnecessary. A six-digit numeric code uses the original wire representation, including for single numeric class prefixes. Deploy both mobile updates before enabling the backend generator.

BleAttendancePacket.kt uses one 20-byte write at the default ATT MTU. Original numeric codes retain the version-1 layout. Version 2 uses a version byte, three bytes from SHA-256 of the full UTF-8 code, and the 16-byte registered device UUID. The connected teacher compares the tag against its active code. This short tag detects mismatches but provides no authentication. Codes are institution-scoped and identical displays across institutions are possible.

## Discovery and range

BleScanner.kt:49 scans at low latency and filters in software. The foreground window is 20 seconds (:57). End-of-scan events distinguish zero callbacks, Bluetooth traffic without a match, malformed or incomplete service data, and valid results. A seven-reading window supplies the median (:275); the weak flag below -80 dBm (:290) is informational. Previously the flag used a single reading below -75. Radio reach controls discovery. No calibrated distances or institution range profiles are established. Foreground scanning, denied permissions, OEM power management and missed scan responses require handset testing. The new manifest and BlePermissionManager split modern scan/advertise permissions by role and request location permission for student scanning.

## Reliability and outstanding work

The client now bounds a GATT attempt at 15 seconds and completes its channel result once. Teacher startup text is set before submitting the native request so it cannot overwrite a faster advertising callback. Native GATT readiness, transport acknowledgement, Flutter acceptance and backend confirmation remain distinct. The UI should be checked on real phones through each stage.

The existing write does not prove possession of the enrolled device's private key. Authenticated challenge-response, teacher authentication and a durable teacher-side pending queue are outstanding. Screen disposal stops the radio and unsaved marks reside in memory. These constraints limit offline teacher recovery and background operation. A secure deferred-sync design must reconcile accepted-at time with the server's live-session check before promising post-expiry replay. Classroom proximity profiles and exportable diagnostics also remain pending.

## Physical validation matrix (pending)

Pair a known-working teacher with a working and a failing student phone, then swap teacher hardware. Record model, Android version, build, permission and battery-saver states. Cover Android 8–11 where supported, 12, 13, 14, 15 and 16 with Samsung, Xiaomi/Redmi, Vivo/iQOO, Oppo, Realme, OnePlus, Motorola and Pixel as available. No pair has been verified here.

Run ten 20-second discovery windows per condition. Count advertiser start successes, native callbacks, parsed results and time to first result. Separately count connections, acknowledged writes, accepted roster entries and confirmed database records. Test short and extended prefixes, multiple students, simultaneous writes, revoked devices, wrong classes and institutions, duplicates, expired sessions, navigation, locks, restart, permissions, Bluetooth off/on, and independent teacher/student network loss.

Measure 1, 3, 5, 10, 15 and 20 metres, inside/outside the room, through a wall and in a seated class. Repeat with phones rotated and pocketed. Record RSSI distribution and success rates by pairing and condition before selecting any enforcement profile.

## Verification

196 backend tests and 35 Flutter tests passed. Flutter analysis reported informational lint findings. Both release builds stopped in Gradle during settings initialization. ADB could not start its server. The Kotlin implementation and physical compatibility remain unverified; keep these revisions together for a staged handset trial before production rollout.
