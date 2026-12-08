# Verified Bluetooth attendance v2 backend

This is a server-side implementation for a future, explicit BLE protocol. The installed apps continue using the legacy GATT packet and endpoint by default. This working tree contains an experimental, compile-time opt-in Android v2 client and teacher session implementation. It has not been exercised on physical phones and must not be enabled in production. There is no Prisma migration in this revision.

## API and trust boundary

Both routes require the authenticated teacher role and are scoped to the teacher's own session. They default to unavailable unless BLE_VERIFIED_ATTENDANCE_ENABLED is true and a server-only BLE_SESSION_SIGNING_KEY_PEM is configured. Use an Ed25519 PKCS#8 private key managed outside source control. Do not configure these variables on Render until the apps, public verification key and deployment procedure are verified.

- POST /api/v1/teacher/attendance/sessions/{sessionId}/ble-credential accepts a canonical Base64 P-256 SPKI public key for the teacher's session. It issues a backend-signed EdDSA JWT containing version, teacher, institution, class, subject, session, teacher public key, issuer, audience and validity. The response is no-store. The header key ID derives from the server public SPKI. The single-key implementation requires coordinated trust updates before key rotation.
- POST /api/v1/teacher/attendance/sessions/{sessionId}/records/ble-verified accepts the session JWT, student ID, device ID, 128-bit lowercase hex nonce, Unix seconds issuedAt, and the teacher and student DER ECDSA signatures in canonical Base64. The endpoint independently validates the JWT, both signatures and eligible session, teacher, active enrollment, captured roster and current active device ownership. It requires a P-256 key on the active approved device. Bearer and refresh tokens are never part of the BLE data design.

The two signatures cover the same UTF-8 JSON array with distinct domain strings. The exact array order is domain, lowercase SHA-256 hex digest of the compact JWT as UTF-8, student UUID, approved device UUID, lowercase nonce, integer issuedAt. Use compact JSON with no extra whitespace. Domain names are BluMark/attendance-challenge/v2 and BluMark/attendance-response/v2. ECDSA uses SHA-256 and DER encoding. Tests use real generated keys and signed fixtures. Kotlin interoperability is not yet tested.

The challenge must fall inside the credential and session validity and be no older than 30 seconds at backend receipt. Up to five seconds of future clock skew is tolerated. There is no post-expiry grace period. A teacher-controlled claimed timestamp is insufficient by itself to prove a submission was accepted before expiry while offline.

A transaction reuses the existing session lock, locks enrollment and device rows against concurrent changes, and checks a session-scoped audit receipt for nonce reuse. It never overwrites an existing present, late or excused record. A permitted absent row can be updated. The record and verification receipt commit together. The session audit event retains version, nonce digest, evidence digest and record ID. A matching retry within the verification window returns the same confirmed record. Existing attendance method values stay compatible, and the audited verified receipt is distinct from a legacy BLE mark. A current student or device status change can prevent a retry. The existing database uniqueness constraint is an additional boundary.

## Release gates

- Implement and test version negotiation, framing, authenticated GATT exchange, proof generation and locally verified teacher credential handling on both Android apps. Digest and verification tests currently cover Node only. Pairing and app authenticity are independent. A public UUID, RSSI or a successful write cannot authorize a v2 check-in.
- Complete a v2 evidence queue with durable acknowledgement and server retry behavior. The prior legacy recovery queue stages IDs only and cannot carry verified evidence. Verify delays, lost replies and post-expiry handling with approved fixtures. A future grace period needs trustworthy pre-expiry evidence.
- Exercise both Android flavor builds and physical compatibility. Use the existing handset matrix and keep RSSI advisory until calibrated. Conventional BLE does not guarantee resistance to a sophisticated relay.
- Preserve explicitly identified legacy operation during mixed app deployment. Introduce enforcement only when both flavors and verifier public trust are ready, and confirm the device credential upgrade and rollback path. Keep the current Render and Supabase services untouched during this preparation.

## Verification

The backend suite passed 212 tests. New tests cover valid dual proofs, changed claims, an untrusted signer, stale proofs, revoked devices, replay conflict and idempotent transaction results. The transaction tests use mocked Prisma and do not demonstrate database lock behavior on Supabase. No v2 APK or physical BLE results are available. No production data, migrations or signing credentials were changed.

Suggested commit message: feat: add opt-in backend verification for BLE attendance proofs


## Experimental Android integration, 9 December

When both flavors are built with BLUMARK_VERIFIED_BLE=true, the Teacher requests an Ed25519-signed session credential bound to a teacher Keystore key. Its active approved-device public keys come from the authenticated session roster. It exposes a separate characteristic instead of the legacy write characteristic. Student builds also require BLUMARK_BLE_TRUST_SPKI containing one or two comma-separated, trusted backend Ed25519 SPKI Base64 values. This intentionally fails closed if configuration, local enrollment, teacher proof or device signing is unavailable. Ed25519 verification uses Tink on supported Android versions; Android 11 device testing is pending. A legacy Student gets a clear unsupported-session message in verified mode. A verified Student refuses a legacy session.

The Student verifies the server-signed JWT and the teacher signature over a fresh hello nonce and both ephemeral P-256 ECDH public keys. HKDF-SHA256 derives direction-specific keys and AES-256-GCM protects subsequent framed messages. The teacher sends a fresh 128-bit nonce and signs the challenge. The Student signs its response with its approved Keystore key. The Teacher validates against the server-provided approved roster, stores the signed proof in account- and session-scoped secure storage, and only then acknowledges local storage. GATT write acknowledgement itself is transport only. The Teacher submits evidence to the v2 backend, which verifies both signatures, active authorization and the nonce before recording verified provenance.

Secure storage retains rejected or unsynchronized evidence. The UI offers a retry. The current backend accepts a new proof only within 30 seconds while a session is active. It can return an already committed receipt after expiry, but cannot safely accept a new delayed check-in. No claim of offline Teacher synchronization after a prolonged network outage is made. Pending records requiring review have no dedicated administrative resolution screen yet.

Compatibility is controlled by build-time flags and must be planned before enabling any verified deployment. Legacy mode continues to exist for installed apps. It is not equivalent to verified attendance. Both mobile flavors and the backend must be deployed as a coordinated rollout with a published legacy retirement date. Existing approved devices without Keystore public keys need an authorized replacement or enrollment process. The backend can trust one previous public verification key during rotation. No production keys, database migrations or infrastructure settings were changed.

The current integration uses a custom GATT framing and secure-channel composition built from platform primitives. It has not undergone independent cryptographic review, Android interoperability testing or a production rollout review. Do not enable it until those checks and staged manual testing are complete. If true durable acknowledgement after a process restart and idempotent lost-ack retry are required, explicitly test and improve reconnect behavior before release. A user giving their phone away and BLE relay attacks remain possible. Signal strength remains advisory and uncalibrated.


## Local follow-up verification

On 9 December, direct Kotlin compilation against the local Android API 36 and Flutter embedding classpath passed. The Node backend suite passed 215 tests. Flutter analysis completed with informational lints, and all 46 Flutter tests passed after correcting a midnight-dependent timestamp expectation. A Kotlin-to-Node canonical transcript comparison passed before the last encrypted-channel change, but a full encrypted GATT exchange has not been verified. Student and Teacher APK build attempts both failed during Gradle settings initialization, before Android packaging. Android runtime, Keystore, advertised discovery and simultaneous handset connections have not been tested.

The verified endpoint now permits a cryptographically valid retry to retrieve an already committed receipt after expiry. It still refuses new late records. The backend supports one explicitly configured previous public signing key for rotation. There is no application-level automatic old-device key upgrade, no physical measurements, and no reliable acceptance of a new record after an extended teacher outage. Production activation remains blocked on completing those workflows and independent protocol review.
