import '../../../core/network/api_exception.dart';
import 'verified_recovery_store.dart';

typedef SubmitVerifiedCheckIn =
    Future<Map<String, dynamic>> Function(VerifiedCheckIn item);

/// An acknowledgement is counted only after the server explicitly confirms a proof.
/// The nonce is reused unchanged after a lost response.
Future<void> synchronizeVerifiedCheckIns({
  required VerifiedRecoveryStore store,
  required RecoveryOwner owner,
  required List<VerifiedCheckIn> items,
  required SubmitVerifiedCheckIn submit,
  required bool Function() ownsSession,
  required DateTime Function() now,
  required void Function(VerifiedCheckIn) onAttempt,
  bool manual = false,
}) async {
  for (final item in items) {
    if (!ownsSession()) return;
    if (!item.needsSync ||
        (!manual && (item.retryAt?.isAfter(now()) ?? false))) {
      continue;
    }

    onAttempt(item);
    final at = now();
    var status = RecoveryStatus.retry;
    try {
      final response = await submit(item);
      if (response['verified'] == true) status = RecoveryStatus.confirmed;
    } on ApiException catch (error) {
      final code = error.statusCode;
      if (code == 401) {
        return; // Keep the evidence for the next authenticated session.
      }
      if (error.attendanceRecovery == 'REQUIRES_REVIEW' &&
          (code == 400 || code == 409)) {
        status = RecoveryStatus.requiresReview;
      } else if (const {400, 403, 404, 409, 422}.contains(code)) {
        status = RecoveryStatus.rejected;
      }
    } catch (_) {
      // Transport failures and a transient token refresh can be retried.
    }
    if (!ownsSession()) return;
    final delay = (2 << item.attempts.clamp(0, 5)).clamp(2, 60);
    await store.recordAttempt(
      owner,
      item,
      status,
      at,
      status == RecoveryStatus.retry
          ? now().add(Duration(seconds: delay))
          : null,
    );
  }
}
