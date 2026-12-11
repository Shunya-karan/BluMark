import 'package:blumark/core/network/api_exception.dart';
import 'package:blumark/features/teacher/data/verified_recovery_store.dart';
import 'package:blumark/features/teacher/data/verified_recovery_sync.dart';
import 'package:flutter_test/flutter_test.dart';

const owner = (institutionId: 'college', teacherId: 'teacher');
const other = (institutionId: 'college', teacherId: 'other');
final start = DateTime.utc(2026, 12, 10);

class MemoryStore implements VerifiedRecoveryStore {
  final rows = <RecoveryOwner, Map<String, VerifiedCheckIn>>{};
  String _key(String session, String nonce) => '$session/$nonce';

  @override
  Future<void> accept(
    RecoveryOwner owner,
    String sessionId,
    Map<String, dynamic> proof, {
    String? className,
    String? subjectName,
    DateTime? startsAt,
  }) async {
    final nonce = proof['nonce'] as String;
    (rows[owner] ??= {}).putIfAbsent(
      _key(sessionId, nonce),
      () => VerifiedCheckIn(
        sessionId: sessionId,
        nonce: nonce,
        proof: Map.of(proof),
        status: RecoveryStatus.pending,
        attempts: 0,
      ),
    );
  }

  @override
  Future<List<VerifiedCheckIn>> list(RecoveryOwner owner) async =>
      rows[owner]?.values.toList() ?? [];

  @override
  Future<void> recordAttempt(
    RecoveryOwner owner,
    VerifiedCheckIn item,
    RecoveryStatus status,
    DateTime at,
    DateTime? retryAt,
  ) async {
    rows[owner]![_key(item.sessionId, item.nonce)] = VerifiedCheckIn(
      sessionId: item.sessionId,
      nonce: item.nonce,
      proof: item.proof,
      status: status,
      attempts: item.attempts + 1,
      retryAt: retryAt,
      lastAttempt: at,
    );
  }
}

Future<void> sync(
  MemoryStore db,
  SubmitVerifiedCheckIn submit, {
  bool manual = false,
  bool Function()? ownsSession,
  DateTime? currentTime,
}) async {
  await synchronizeVerifiedCheckIns(
    store: db,
    owner: owner,
    items: await db.list(owner),
    now: () => currentTime ?? start,
    ownsSession: ownsSession ?? () => true,
    onAttempt: (_) {},
    submit: submit,
    manual: manual,
  );
}

void main() {
  test(
    'lost acknowledgement keeps the same proof and retries only when due',
    () async {
      final db = MemoryStore();
      final proof = {'nonce': 'proof-a', 'teacherSignature': 'original'};
      await db.accept(owner, 'session', proof);
      await sync(
        db,
        (_) async => throw const ApiException('Connection interrupted'),
      );
      final retry = (await db.list(owner)).single;
      expect(retry.status, RecoveryStatus.retry);
      expect(retry.attempts, 1);
      expect(retry.retryAt, start.add(const Duration(seconds: 2)));
      await sync(db, (_) async => fail('Should respect backoff'));
      // A new invocation uses only persisted state. The server returns the receipt.
      await sync(db, (item) async {
        expect(item.proof, proof);
        return {'verified': true, 'reused': true};
      }, currentTime: start.add(const Duration(seconds: 3)));
      await db.accept(owner, 'session', proof);
      expect((await db.list(owner)).single.status, RecoveryStatus.confirmed);
      expect(await db.list(other), isEmpty);
      await sync(db, (_) async => fail('Should skip a confirmed record'));
    },
  );

  test(
    'partial failure leaves confirmed, rejected and retryable records distinguishable',
    () async {
      final db = MemoryStore();
      for (final nonce in [
        'success',
        'expired',
        'revoked',
        'retry',
        'unconfirmed',
      ]) {
        await db.accept(owner, 'session', {'nonce': nonce});
      }
      await sync(db, (item) async {
        switch (item.nonce) {
          case 'expired':
            throw const ApiException(
              'Session expired',
              statusCode: 409,
              attendanceRecovery: 'REQUIRES_REVIEW',
            );
          case 'revoked':
            throw const ApiException('Device revoked', statusCode: 403);
          case 'retry':
            throw const ApiException('Service unavailable', statusCode: 503);
          case 'unconfirmed':
            return {'verified': false};
          default:
            return {'verified': true};
        }
      });
      expect((await db.list(owner)).map((item) => item.status), [
        RecoveryStatus.confirmed,
        RecoveryStatus.requiresReview,
        RecoveryStatus.rejected,
        RecoveryStatus.retry,
        RecoveryStatus.retry,
      ]);
    },
  );

  test(
    'authentication expiry stops the batch and account switching discards stale UI results',
    () async {
      final db = MemoryStore();
      await db.accept(owner, 'session', {'nonce': 'a'});
      await db.accept(owner, 'session', {'nonce': 'b'});
      final attempted = <String>[];
      await sync(db, (item) async {
        attempted.add(item.nonce);
        throw const ApiException('Sign in', statusCode: 401);
      });
      expect(attempted, ['a']);
      expect((await db.list(owner)).every((item) => item.needsSync), isTrue);

      var signedIn = true;
      await sync(db, (item) async {
        signedIn = false;
        return {'verified': true};
      }, ownsSession: () => signedIn);
      expect((await db.list(owner)).every((item) => item.needsSync), isTrue);
      expect(await db.list(other), isEmpty);
    },
  );
}
