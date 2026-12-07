import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/ble/ble_attendance_channel.dart';

enum BleAdvertisingPhase {
  inactive,
  starting,
  advertising,
  failed,
  bluetoothDisabled,
  permissionDenied,
  expired,
  ended,
  teacherControlsOnly,
}

class TeacherLiveBleSessionState {
  const TeacherLiveBleSessionState({
    this.sessionId,
    this.sessionCode,
    this.className,
    this.subjectName,
    this.sessionStatus,
    this.startsAt,
    this.expiresAt,
    this.enableBle = true,
    this.phase = BleAdvertisingPhase.inactive,
    this.statusMessage = 'Starting Bluetooth…',
    this.errorCode,
    this.bleStarted = false,
    this.bleStarting = false,
    this.bleAttempted = false,
    this.bleMarkedCount = 0,
    this.localSelections = const {},
    this.bleSelections = const {},
    this.bleReceivedAt = const {},
    this.savedStatuses = const {},
    this.existingRecordIds = const {},
    this.studentsByApprovedDevice = const {},
    this.loadedSessionId,
  });

  final String? sessionId;
  final String? sessionCode;
  final String? className;
  final String? subjectName;
  final String? sessionStatus;
  final DateTime? startsAt;
  final DateTime? expiresAt;
  final bool enableBle;
  final BleAdvertisingPhase phase;
  final String statusMessage;
  final Object? errorCode;
  final bool bleStarted;
  final bool bleStarting;
  final bool bleAttempted;
  final int bleMarkedCount;
  final Map<String, String> localSelections;
  final Map<String, String> bleSelections;
  final Map<String, DateTime> bleReceivedAt;
  final Map<String, String> savedStatuses;
  final Map<String, String> existingRecordIds;
  final Map<String, String> studentsByApprovedDevice;
  final String? loadedSessionId;

  bool get hasActiveSession =>
      sessionId != null &&
      sessionId!.isNotEmpty &&
      sessionStatus == 'ACTIVE' &&
      (expiresAt == null || expiresAt!.isAfter(DateTime.now()));

  bool get isGenuinelyAdvertising =>
      phase == BleAdvertisingPhase.advertising && bleStarted;

  int get unsavedPendingCount {
    var count = 0;
    for (final entry in localSelections.entries) {
      if (bleSelections.containsKey(entry.key) ||
          entry.value != savedStatuses[entry.key]) {
        count++;
      }
    }
    return count;
  }

  TeacherLiveBleSessionState copyWith({
    String? sessionId,
    String? sessionCode,
    String? className,
    String? subjectName,
    String? sessionStatus,
    DateTime? startsAt,
    DateTime? expiresAt,
    bool? enableBle,
    BleAdvertisingPhase? phase,
    String? statusMessage,
    Object? errorCode,
    bool clearErrorCode = false,
    bool? bleStarted,
    bool? bleStarting,
    bool? bleAttempted,
    int? bleMarkedCount,
    Map<String, String>? localSelections,
    Map<String, String>? bleSelections,
    Map<String, DateTime>? bleReceivedAt,
    Map<String, String>? savedStatuses,
    Map<String, String>? existingRecordIds,
    Map<String, String>? studentsByApprovedDevice,
    String? loadedSessionId,
  }) {
    return TeacherLiveBleSessionState(
      sessionId: sessionId ?? this.sessionId,
      sessionCode: sessionCode ?? this.sessionCode,
      className: className ?? this.className,
      subjectName: subjectName ?? this.subjectName,
      sessionStatus: sessionStatus ?? this.sessionStatus,
      startsAt: startsAt ?? this.startsAt,
      expiresAt: expiresAt ?? this.expiresAt,
      enableBle: enableBle ?? this.enableBle,
      phase: phase ?? this.phase,
      statusMessage: statusMessage ?? this.statusMessage,
      errorCode: clearErrorCode ? null : (errorCode ?? this.errorCode),
      bleStarted: bleStarted ?? this.bleStarted,
      bleStarting: bleStarting ?? this.bleStarting,
      bleAttempted: bleAttempted ?? this.bleAttempted,
      bleMarkedCount: bleMarkedCount ?? this.bleMarkedCount,
      localSelections: localSelections ?? this.localSelections,
      bleSelections: bleSelections ?? this.bleSelections,
      bleReceivedAt: bleReceivedAt ?? this.bleReceivedAt,
      savedStatuses: savedStatuses ?? this.savedStatuses,
      existingRecordIds: existingRecordIds ?? this.existingRecordIds,
      studentsByApprovedDevice:
          studentsByApprovedDevice ?? this.studentsByApprovedDevice,
      loadedSessionId: loadedSessionId ?? this.loadedSessionId,
    );
  }
}

final teacherLiveBleSessionProvider =
    NotifierProvider<TeacherLiveBleSessionNotifier, TeacherLiveBleSessionState>(
      TeacherLiveBleSessionNotifier.new,
    );

class TeacherLiveBleSessionNotifier
    extends Notifier<TeacherLiveBleSessionState> {
  StreamSubscription<BleAttendanceEvent>? _bleSubscription;
  Timer? _bleExpiryTimer;
  bool _loggedInactiveBleSkip = false;

  @override
  TeacherLiveBleSessionState build() {
    ref.onDispose(() {
      _bleExpiryTimer?.cancel();
      unawaited(_bleSubscription?.cancel());
    });
    return const TeacherLiveBleSessionState();
  }

  Future<void> syncRoster({
    required String sessionId,
    required Map<String, dynamic> session,
    required List<dynamic> roster,
    required bool enableBle,
    bool forceReloadRoster = false,
  }) async {
    final switchingSession =
        state.sessionId != null && state.sessionId != sessionId;
    if (switchingSession && state.bleStarted) {
      await _stopNativeBleOnly();
    }

    final classSubject = session['classSubject'] as Map?;
    final subject = classSubject?['subject'] as Map?;
    final schoolClass = classSubject?['schoolClass'] as Map?;
    final subjectName = subject?['name']?.toString() ?? 'Subject';
    final className = schoolClass?['name']?.toString() ?? 'Class';
    final division = schoolClass?['division']?.toString() ?? '';
    final fullClassName = division.isNotEmpty
        ? '$className ($division)'
        : className;
    final sessionCode = session['sessionCode']?.toString();
    final sessionStatus = session['status']?.toString() ?? 'ACTIVE';
    final startsAt = DateTime.tryParse(
      session['startsAt']?.toString() ?? '',
    )?.toLocal();
    final expiresAt = DateTime.tryParse(
      session['expiresAt']?.toString() ?? '',
    )?.toLocal();

    final deviceMap = <String, String>{
      for (final item in roster)
        if (item is Map &&
            item['student']?['approvedDeviceId'] is String &&
            item['student']?['id'] is String)
          item['student']['approvedDeviceId'] as String:
              item['student']['id'] as String,
    };

    final shouldPopulate =
        switchingSession ||
        forceReloadRoster ||
        state.loadedSessionId != sessionId;

    var localSelections = switchingSession
        ? <String, String>{}
        : Map<String, String>.from(state.localSelections);
    var savedStatuses = switchingSession
        ? <String, String>{}
        : Map<String, String>.from(state.savedStatuses);
    var existingRecordIds = switchingSession
        ? <String, String>{}
        : Map<String, String>.from(state.existingRecordIds);
    var bleSelections = switchingSession
        ? <String, String>{}
        : Map<String, String>.from(state.bleSelections);
    var bleReceivedAt = switchingSession
        ? <String, DateTime>{}
        : Map<String, DateTime>.from(state.bleReceivedAt);

    if (shouldPopulate) {
      for (final item in roster) {
        if (item is! Map) continue;
        final student = item['student'] as Map?;
        final attendance = item['attendance'] as Map?;
        final studentId = student?['id'] as String?;
        if (studentId == null) continue;
        final status = attendance?['status'] as String?;
        final recordId = attendance?['id'] as String?;
        if (status != null && status.toUpperCase() != 'UNMARKED') {
          savedStatuses[studentId] = status.toUpperCase();
          if (!bleSelections.containsKey(studentId)) {
            localSelections[studentId] = status.toUpperCase();
          }
        }
        if (recordId != null) {
          existingRecordIds[studentId] = recordId;
        }
      }
    }

    if (switchingSession) {
      _loggedInactiveBleSkip = false;
    }

    var nextState = state.copyWith(
      sessionId: sessionId,
      sessionCode: sessionCode,
      className: fullClassName,
      subjectName: subjectName,
      sessionStatus: sessionStatus,
      startsAt: startsAt,
      expiresAt: expiresAt,
      enableBle: switchingSession ? enableBle : (state.enableBle && enableBle),
      localSelections: localSelections,
      savedStatuses: savedStatuses,
      existingRecordIds: existingRecordIds,
      bleSelections: bleSelections,
      bleReceivedAt: bleReceivedAt,
      studentsByApprovedDevice: deviceMap,
      loadedSessionId: sessionId,
      bleAttempted: switchingSession ? false : state.bleAttempted,
      bleMarkedCount: switchingSession ? 0 : state.bleMarkedCount,
    );

    if (sessionStatus != 'ACTIVE') {
      if (state.bleStarted) {
        await _stopNativeBleOnly();
      }
      if (!_loggedInactiveBleSkip) {
        _loggedInactiveBleSkip = true;
        BleAttendanceChannel.log(
          'TEACHER',
          'BLE initialization not requested: session is not active '
              'sessionCode=${sessionCode ?? '<missing>'} '
              'status=$sessionStatus',
        );
      }
      nextState = nextState.copyWith(
        bleStarted: false,
        bleStarting: false,
        phase: sessionStatus == 'EXPIRED'
            ? BleAdvertisingPhase.expired
            : BleAdvertisingPhase.ended,
        statusMessage: sessionStatus == 'EXPIRED'
            ? 'Session expired — Bluetooth is stopped'
            : 'Session $sessionStatus — Bluetooth is stopped',
      );
      state = nextState;
      return;
    }

    state = nextState;
    await _ensureBleStarted(session);
  }

  Future<void> _ensureBleStarted(
    Map<String, dynamic> session, {
    bool isRetry = false,
  }) async {
    final code = session['sessionCode'] as String?;
    final enableBle = state.enableBle;
    BleAttendanceChannel.log(
      'TEACHER',
      'Active Attendance BLE initialization requested '
          'sessionCode=${code ?? '<missing>'} enabled=$enableBle',
    );
    if (!enableBle) {
      if (state.statusMessage != 'Teacher controls only') {
        state = state.copyWith(
          phase: BleAdvertisingPhase.teacherControlsOnly,
          statusMessage: 'Teacher controls only',
        );
      }
      return;
    }
    if (code == null ||
        code.isEmpty ||
        state.bleStarting ||
        state.bleStarted) {
      BleAttendanceChannel.log(
        'TEACHER',
        'BLE initialization skipped sessionCode=${code ?? '<missing>'} '
            'alreadyStarting=${state.bleStarting} alreadyStarted=${state.bleStarted}',
      );
      return;
    }

    if (!isRetry && state.bleAttempted) return;
    state = state.copyWith(bleAttempted: true, clearErrorCode: true);

    if (!RegExp(r'^(?:[0-9]{6}|.{1,10}[0-9]{5})$').hasMatch(code)) {
      state = state.copyWith(
        phase: BleAdvertisingPhase.failed,
        statusMessage:
            'This session code is unsupported. End this session and create a new one.',
      );
      return;
    }

    final expiryValue = session['expiresAt']?.toString();
    final expiry = expiryValue == null
        ? null
        : DateTime.tryParse(expiryValue)?.toLocal();
    if (expiry != null && !expiry.isAfter(DateTime.now())) {
      BleAttendanceChannel.log(
        'TEACHER',
        'BLE advertising not started: session already expired sessionCode=$code',
      );
      state = state.copyWith(
        phase: BleAdvertisingPhase.expired,
        statusMessage: 'Session expired — Bluetooth is stopped',
      );
      await _bleSubscription?.cancel();
      _bleSubscription = null;
      return;
    }

    state = state.copyWith(
      bleStarting: true,
      phase: BleAdvertisingPhase.starting,
      statusMessage: 'Checking Bluetooth permissions…',
    );
    try {
      BleAttendanceChannel.log(
        'TEACHER',
        'Requesting Bluetooth permissions for sessionCode=$code',
      );
      final permitted = await BleAttendanceChannel.instance.requestPermissions(
        role: 'TEACHER',
      );
      BleAttendanceChannel.log(
        'TEACHER',
        'Bluetooth permission result granted=$permitted sessionCode=$code',
      );
      if (!permitted) {
        BleAttendanceChannel.log(
          'TEACHER',
          'BLE advertising not started: permissions denied sessionCode=$code',
        );
        state = state.copyWith(
          bleStarting: false,
          phase: BleAdvertisingPhase.permissionDenied,
          statusMessage: 'Bluetooth permission is required',
        );
        return;
      }

      _bleSubscription ??= BleAttendanceChannel.instance.events.listen((event) {
        if (event.type == 'status') {
          final rawState = event.data['state']?.toString() ?? 'Ready';
          final errCode = event.data['errorCode'];
          BleAttendanceChannel.log(
            'TEACHER',
            'BLE status event state=$rawState errorCode=$errCode',
          );
          if (rawState == 'advertising') {
            state = state.copyWith(
              phase: BleAdvertisingPhase.advertising,
              statusMessage: 'Advertising session code over Bluetooth LE',
              clearErrorCode: true,
            );
          } else if (rawState == 'error') {
            state = state.copyWith(
              bleStarted: false,
              phase: BleAdvertisingPhase.failed,
              errorCode: errCode,
              statusMessage: errCode != null
                  ? 'Bluetooth advertising failed (code $errCode)'
                  : 'Bluetooth advertising failed',
            );
          } else {
            state = state.copyWith(statusMessage: rawState);
          }
          return;
        }

        final activeCode = state.sessionCode;
        final activeExpiry = state.expiresAt;
        if (event.type != 'attendanceAttempt' ||
            activeCode == null ||
            event.data['sessionCode'] != activeCode ||
            (activeExpiry != null && !activeExpiry.isAfter(DateTime.now()))) {
          if (event.type == 'attendanceAttempt') {
            BleAttendanceChannel.log(
              'TEACHER',
              'Attendance request ignored: session mismatch or expired '
                  'receivedSessionCode=${event.data['sessionCode']} '
                  'activeSessionCode=$activeCode',
            );
          }
          return;
        }
        final deviceId = event.data['deviceId'] as String?;
        if (deviceId == null) return;
        final studentId = state.studentsByApprovedDevice[deviceId];
        if (studentId == null) {
          state = state.copyWith(
            statusMessage:
                'Request rejected: device is not approved for this class',
          );
          return;
        }
        if (state.localSelections[studentId] == 'PRESENT' ||
            state.savedStatuses[studentId] == 'PRESENT') {
          return;
        }
        if (state.savedStatuses[studentId] == 'EXCUSED' ||
            state.savedStatuses[studentId] == 'LATE') {
          return;
        }
        final nextLocal = Map<String, String>.from(state.localSelections)
          ..[studentId] = 'PRESENT';
        final nextBle = Map<String, String>.from(state.bleSelections)
          ..[studentId] = deviceId;
        final nextTimes = Map<String, DateTime>.from(state.bleReceivedAt)
          ..[studentId] = DateTime.now();
        state = state.copyWith(
          localSelections: nextLocal,
          bleSelections: nextBle,
          bleReceivedAt: nextTimes,
          bleMarkedCount: state.bleMarkedCount + 1,
          statusMessage: 'Attendance received — ready to save',
        );
      });

      if (expiry != null && !expiry.isAfter(DateTime.now())) {
        BleAttendanceChannel.log(
          'TEACHER',
          'BLE initialization stopped: session expired after permission request '
              'sessionCode=$code',
        );
        state = state.copyWith(
          bleStarting: false,
          phase: BleAdvertisingPhase.expired,
          statusMessage: 'Session expired — Bluetooth is stopped',
        );
        return;
      }

      state = state.copyWith(
        phase: BleAdvertisingPhase.starting,
        statusMessage: 'Starting Bluetooth advertising…',
      );
      await BleAttendanceChannel.instance.startTeacherSession(code);
      BleAttendanceChannel.log(
        'TEACHER',
        'Teacher BLE start request accepted by native channel sessionCode=$code',
      );
      state = state.copyWith(
        bleStarted: true,
        bleStarting: false,
      );
      _bleExpiryTimer?.cancel();
      if (expiry != null) {
        _bleExpiryTimer = Timer(
          expiry.difference(DateTime.now()),
          stopBleAtExpiry,
        );
      }
    } catch (error) {
      BleAttendanceChannel.log(
        'TEACHER',
        'BLE initialization failed sessionCode=$code error=$error',
      );
      final lower = error.toString().toLowerCase();
      final phase = lower.contains('permission')
          ? BleAdvertisingPhase.permissionDenied
          : (lower.contains('turned off') ||
                    lower.contains('bluetooth is off') ||
                    lower.contains('unavailable'))
                ? BleAdvertisingPhase.bluetoothDisabled
                : BleAdvertisingPhase.failed;
      state = state.copyWith(
        bleStarting: false,
        bleStarted: false,
        phase: phase,
        statusMessage: 'Bluetooth unavailable: $error',
      );
      await _bleSubscription?.cancel();
      _bleSubscription = null;
    }
  }

  Future<void> retryAdvertising(Map<String, dynamic> session) async {
    if (state.bleStarted) {
      await _stopNativeBleOnly();
    }
    state = state.copyWith(
      bleStarted: false,
      bleStarting: false,
      bleAttempted: false,
      enableBle: true,
    );
    await _ensureBleStarted(session, isRetry: true);
  }

  Future<void> stopBleAtExpiry() async {
    BleAttendanceChannel.log(
      'TEACHER',
      'Stopping BLE because attendance session expired',
    );
    try {
      if (state.bleStarted) {
        await BleAttendanceChannel.instance.stopTeacherSession();
      }
      state = state.copyWith(
        bleStarted: false,
        sessionStatus: 'EXPIRED',
        phase: BleAdvertisingPhase.expired,
        statusMessage: 'Session expired — Bluetooth is stopped',
      );
    } catch (error) {
      state = state.copyWith(
        bleStarted: false,
        sessionStatus: 'EXPIRED',
        phase: BleAdvertisingPhase.expired,
        statusMessage: 'Session expired; Bluetooth stop failed: $error',
      );
    }
  }

  void setManualSelection(String studentId, String status) {
    final nextLocal = Map<String, String>.from(state.localSelections)
      ..[studentId] = status;
    final nextBle = Map<String, String>.from(state.bleSelections)
      ..remove(studentId);
    state = state.copyWith(
      localSelections: nextLocal,
      bleSelections: nextBle,
    );
  }

  void markAllPresent(List<dynamic> roster) {
    final nextLocal = Map<String, String>.from(state.localSelections);
    for (final item in roster) {
      if (item is! Map) continue;
      final student = item['student'];
      final studentId = student is Map ? student['id']?.toString() : null;
      if (studentId != null && studentId.isNotEmpty) {
        nextLocal[studentId] = 'PRESENT';
      }
    }
    state = state.copyWith(localSelections: nextLocal);
  }

  void clearUnsavedSelections() {
    state = state.copyWith(
      localSelections: {},
      bleSelections: {},
      bleReceivedAt: {},
      loadedSessionId: null,
    );
  }

  void rememberSavedRecords(Map<String, dynamic> result) {
    final records = result['records'] as List?;
    if (records == null) return;
    final nextExisting = Map<String, String>.from(state.existingRecordIds);
    final nextSaved = Map<String, String>.from(state.savedStatuses);
    for (final record in records.whereType<Map>()) {
      final studentId = (record['student'] as Map?)?['id'] as String?;
      final id = record['id'] as String?;
      final status = record['status'] as String?;
      if (studentId == null || id == null || status == null) continue;
      nextExisting[studentId] = id;
      nextSaved[studentId] = status;
    }
    state = state.copyWith(
      existingRecordIds: nextExisting,
      savedStatuses: nextSaved,
    );
  }

  void removeBleQueuedStudents(Iterable<String> studentIds) {
    final nextBle = Map<String, String>.from(state.bleSelections);
    for (final id in studentIds) {
      nextBle.remove(id);
    }
    state = state.copyWith(bleSelections: nextBle);
  }

  void markRosterRefreshNeeded() {
    state = state.copyWith(loadedSessionId: '');
  }

  Future<String?> stopAndClearAfterSessionEnded() async {
    _bleExpiryTimer?.cancel();
    _bleExpiryTimer = null;
    String? stopError;
    if (state.bleStarted) {
      try {
        await BleAttendanceChannel.instance.stopTeacherSession();
      } catch (error) {
        stopError = error.toString();
      }
    }
    await _bleSubscription?.cancel();
    _bleSubscription = null;
    state = const TeacherLiveBleSessionState();
    return stopError;
  }

  Future<void> _stopNativeBleOnly() async {
    _bleExpiryTimer?.cancel();
    _bleExpiryTimer = null;
    try {
      await BleAttendanceChannel.instance.stopTeacherSession();
    } catch (_) {
      // Best-effort cleanup when switching or ending sessions.
    }
    await _bleSubscription?.cancel();
    _bleSubscription = null;
  }
}
