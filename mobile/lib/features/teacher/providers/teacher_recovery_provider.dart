import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../data/pending_ble_attendance.dart';
import '../data/verified_recovery_store.dart';
import '../data/verified_recovery_sync.dart';
import 'teacher_providers.dart';

final verifiedRecoveryStoreProvider = Provider<VerifiedRecoveryStore>(
  (ref) => SqliteVerifiedRecoveryStore(),
);

final teacherRecoveryProvider =
    NotifierProvider<TeacherRecoveryController, TeacherRecoveryState>(
      TeacherRecoveryController.new,
    );

class TeacherRecoveryState {
  const TeacherRecoveryState({
    this.items = const [],
    this.legacy = const {},
    this.syncing = false,
    this.failed = false,
    this.currentNonce,
  });
  final List<VerifiedCheckIn> items;
  final Map<String, int> legacy;
  final bool syncing;
  final bool failed;
  final String? currentNonce;
  int get unresolved =>
      items.where((item) => item.status != RecoveryStatus.confirmed).length +
      legacy.values.fold(0, (sum, count) => sum + count);
}

class TeacherRecoveryController extends Notifier<TeacherRecoveryState> {
  Future<void>? _job;
  bool _disposed = false;
  bool _foreground = true;

  RecoveryOwner? get _owner {
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.role != 'TEACHER' ||
        user.institutionId.isEmpty ||
        user.mustChangePassword) {
      return null;
    }
    return (institutionId: user.institutionId, teacherId: user.id);
  }

  @override
  TeacherRecoveryState build() {
    ref.listen(authProvider, (previous, next) {
      if (previous?.user?.id != next.user?.id ||
          previous?.user?.institutionId != next.user?.institutionId ||
          previous?.status != next.status) {
        state = const TeacherRecoveryState();
        unawaited(Future<void>.microtask(sync));
      }
    });
    final timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_foreground) unawaited(sync());
    });
    final lifecycle = AppLifecycleListener(
      onStateChange: (value) {
        _foreground = value == AppLifecycleState.resumed;
        if (_foreground) unawaited(sync());
      },
    );
    ref.onDispose(() {
      _disposed = true;
      timer.cancel();
      lifecycle.dispose();
    });
    unawaited(Future<void>.microtask(sync));
    return const TeacherRecoveryState();
  }

  Future<void> accept(
    String sessionId,
    Map<String, dynamic> proof, {
    String? className,
    String? subjectName,
    DateTime? startsAt,
  }) async {
    final owner = _owner;
    if (owner == null) throw StateError('Teacher session is unavailable');
    await ref
        .read(verifiedRecoveryStoreProvider)
        .accept(
          owner,
          sessionId,
          proof,
          className: className,
          subjectName: subjectName,
          startsAt: startsAt,
        );
  }

  Future<void> sync({bool manual = false}) async {
    if (_disposed || !_foreground && !manual) return;
    final owner = _owner;
    if (owner == null) return;
    final generation = SecureStorageService.sessionGeneration;
    bool stillOwns() =>
        !_disposed &&
        _owner == owner &&
        SecureStorageService.sessionGeneration == generation;
    final running = _job;
    if (running != null) {
      if (!manual) return;
      await running;
      if (!stillOwns()) return;
      if (_job != null) {
        await _job;
        return;
      }
    }
    final job = _run(owner, generation, stillOwns, manual);
    _job = job;
    try {
      await job;
    } finally {
      if (identical(_job, job)) _job = null;
    }
  }

  Future<void> _run(
    RecoveryOwner owner,
    int generation,
    bool Function() stillOwns,
    bool manual,
  ) async {
    final store = ref.read(verifiedRecoveryStoreProvider);
    final repository = ref.read(teacherRepositoryProvider);
    try {
      final legacy = await PendingBleAttendance.sessionCounts(
        owner.institutionId,
        owner.teacherId,
      );
      final items = await store.list(owner);
      if (!stillOwns()) return;
      if (items.isNotEmpty ||
          state.items.isNotEmpty ||
          legacy.isNotEmpty ||
          state.legacy.isNotEmpty ||
          state.failed) {
        state = TeacherRecoveryState(items: items, legacy: legacy);
      }
      final refreshed = <String>{};
      await synchronizeVerifiedCheckIns(
        store: store,
        owner: owner,
        items: items,
        ownsSession: stillOwns,
        now: DateTime.now,
        manual: manual,
        onAttempt: (item) {
          state = TeacherRecoveryState(
            items: state.items,
            legacy: legacy,
            syncing: true,
            currentNonce: item.nonce,
          );
        },
        submit: (item) async {
          final result = await repository.recordVerifiedBle(
            item.sessionId,
            item.proof,
            expectedGeneration: generation,
          );
          if (result['verified'] == true) refreshed.add(item.sessionId);
          return result;
        },
      );
      if (!stillOwns()) return;
      if (items.isEmpty) return;
      final latest = await store.list(owner);
      if (!stillOwns()) return;
      state = TeacherRecoveryState(items: latest, legacy: legacy);
      for (final session in refreshed) {
        ref.invalidate(teacherSessionRosterProvider(session));
      }
      if (refreshed.isNotEmpty) {
        ref.invalidate(teacherAttendanceHistoryProvider);
        ref.invalidate(teacherAttendanceSummaryProvider);
        ref.invalidate(teacherDashboardProvider);
        ref.invalidate(teacherDashboardSummaryProvider);
      }
    } catch (_) {
      if (stillOwns()) {
        state = TeacherRecoveryState(
          items: state.items,
          legacy: state.legacy,
          failed: true,
        );
      }
    }
  }
}

final recoveredSessionDetailsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, id) {
      ref.watch(
        authProvider.select(
          (auth) => (auth.user?.id, auth.user?.institutionId, auth.status),
        ),
      );
      return ref
          .watch(teacherRepositoryProvider)
          .getAttendanceSessionDetails(id);
    });
