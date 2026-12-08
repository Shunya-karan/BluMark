# Phase 2 implementation status

[Phase 2.1 audit](PHASE-2-1-BLE-AUDIT.md) describes the existing protocol, payload and threat model. This revision introduces compatible enrollment and recovery changes and retains the existing BLE wire format. No database changes, deployment changes, branch creation, commits or pushes were performed.

| Subphase | Status |
| --- | --- |
| 2.2 Device identity | Android Student creates a P-256 signing key in Android Keystore. The platform does not export the private key. New registrations and replacements, including replacement at sign-in, send SPKI and an ECDSA proof bound to the installation identifier. The backend validates the signature and curve before sending the key to the existing approval workflow. Older mobile clients send neither field and can still register. This proves key possession at enrollment, not Android hardware attestation or possession at attendance time. Hardware backing depends on the handset, and keyless approved devices retain legacy behavior. |
| 2.3–2.5 Teacher credentials, challenge, server proof and replay | Open. The current attendance payload and endpoint still use legacy identifiers. Backend roster and approval checks continue to apply. New enrollment keys alone make no change to the security of an attendance mark. |
| 2.6 Offline recovery | Teacher stages each accepted legacy device/roster match in account-, institution- and session-scoped secure storage before updating the roster. Reopening the session loads pending marks that still match the authorized roster. Saved or explicitly discarded entries are removed. Restart, account switch and Android storage behavior still need physical testing. Native acknowledgement remains transport-level. The existing active-session-only server rule still applies, so locally retained expired marks cannot sync automatically. No post-expiry grace period or automatic background retries were added. |
| 2.7 Advertising/GATT | Advertising now waits for successful GATT service registration. Replaced GATT and advertiser instances ignore stale start callbacks. No change to the legacy advertisement format or attendance characteristic. |
| 2.8 Proximity/relay | No threshold or RSSI changes. There is no cryptographic distance guarantee. Classroom calibration is pending. |
| 2.9 Feedback/logging | Teacher status distinguishes local storage failure during intake. Existing native GATT receipt remains separate from a server-confirmed mark. Full security event telemetry and protocol-specific UI remain open. |
| 2.10 Validation | Backend: 204 passed. Flutter: 45 passed, with 3 focused attendance and recovery tests passing again after the final account cleanup change. Flutter analysis reported informational lints. Both release APK attempts failed before Kotlin compilation with the existing Gradle settings initialization error. No physical handset validation. |

## Enrollment interoperability

The registration statement is UTF-8 for three newline-delimited fields: protocol domain BluMark/device-registration/v1, the 64-character lowercase installation identifier, and canonical Base64 SPKI. No trailing newline is appended. The signature is DER ECDSA using SHA-256. The registration request adds publicKey and keyProof as an optional pair. The backend persists only the validated public key and never accepts an incomplete pair. The proof is reusable for the same installation and is not an attendance challenge. A P-256 key without proof supplied by a custom client is rejected. Existing released apps do not send either field.

## Next protocol and rollout decision

1. Deploy compatible key enrollment on the existing backend before releasing an app that sends the new fields. Exercise registration, rejection, approval and replacement with test accounts. Existing approved devices must not silently replace credentials after key loss.
2. Agree on the v2 evidence and provenance model before changing BLE. Keep advertising compact. Transfer a signed teacher credential and bounded challenge over GATT. Bind teacher session keys to teacher, class, institution, session and expiry. Use an explicit canonical encoding, algorithm and key ID. Design verification using the offline student's trusted backend public keys and cached eligibility. Provide signed test vectors and a key rotation policy.
3. Before enabling v2 marks, require the backend to verify student and teacher proof and validate roster membership, active enrollment, approval, challenge expiry and session timing in one transaction. Define a one-time challenge key and a stable idempotency key. Keep legacy workflow provenance separate from verified v2 and manual marks. Add any required uniqueness constraints and migration for approval. Never infer v2 verification from method BLE alone.
4. Persist verified evidence before application-level acknowledgement. A bounded synchronization window must accept only evidence witnessed during the active session, with a documented device revocation policy. Closing a session must never allow issuance of a new challenge. Show rejected and pending records clearly and allow authorized recovery, without retaining private keys or bearer tokens in the queue.
5. Ship both compatible mobile flavors, then test old/old, old/new, new/old and new/new pairs. Agree on a legacy sunset before enforcing v2. Verify Bluetooth off/on, lost replies, duplicate submissions, app restarts and revoked keys with the handset matrix in the audit. Keep production on the existing branch and services.

## Changed files

- Backend: auth service and validation; student service and validation; attendanceDeviceKey utility and tests.
- Android: MainActivity, AttendanceDeviceCredential, BleLifecycleManager, BleGattServer and BleAdvertiser.
- Flutter: attendance_device_registration; student repository and auth remote data source; teacher live-session provider, active attendance screen, pending attendance storage and storage test.
- Suggested commit: feat: enroll Android attendance keys and recover pending BLE check-ins
