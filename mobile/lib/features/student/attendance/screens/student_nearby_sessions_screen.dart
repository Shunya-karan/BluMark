import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/ble/ble_attendance_channel.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/student_ble_attendance_card.dart';

final _submittedSessionsProvider = StateProvider<Set<String>>((ref) {
  ref.watch(authProvider.select((state) => state.user?.id));
  return {};
});

final _approvedDeviceIdProvider = StateProvider<String?>(
  (ref) =>
      ref.watch(authProvider.select((state) => state.user?.attendanceDeviceId)),
);

enum _FeedbackKind { info, sent, error }

class StudentNearbySessionsScreen extends ConsumerStatefulWidget {
  const StudentNearbySessionsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<StudentNearbySessionsScreen> createState() =>
      _StudentNearbySessionsScreenState();
}

class _StudentNearbySessionsScreenState
    extends ConsumerState<StudentNearbySessionsScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final Map<String, Map<String, dynamic>> _sessions = {};
  final Map<String, DateTime> _lastDuplicateSessionLog = {};
  final _searchController = TextEditingController();
  late final AnimationController _radarController;
  StreamSubscription<BleAttendanceEvent>? _events;
  Timer? _availabilityTimer;
  Map<String, dynamic> _deviceStatus = const {};
  String _searchQuery = '';
  String? _message;
  _FeedbackKind _feedbackKind = _FeedbackKind.info;
  String? _submittingKey;
  bool _scanning = false;
  bool _scanBusy = false;
  bool _loadingStatus = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
    unawaited(_refreshDeviceStatus());
    unawaited(_refreshDeviceApproval());
    if (BleAttendanceChannel.verifiedMode) {
      final user = ref.read(authProvider).user;
      if (user != null) {
        unawaited(
          _verifiedClasses(
            user.id,
            user.institutionId,
          ).then<void>((_) {}, onError: (Object _) {}),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _radarController.dispose();
    _searchController.dispose();
    _events?.cancel();
    _availabilityTimer?.cancel();
    if (_scanning) unawaited(BleAttendanceChannel.instance.stopStudentScan());
    super.dispose();
  }

  void _syncRadarAnimation(bool scanning) {
    if (scanning) {
      if (!_radarController.isAnimating) {
        _radarController.repeat();
      }
    } else {
      if (_radarController.isAnimating) {
        _radarController.stop();
        _radarController.reset();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDeviceStatus());
      unawaited(_refreshDeviceApproval());
    }
  }

  Future<void> _refreshDeviceApproval() async {
    final studentId = ref.read(authProvider).user?.id;
    if (studentId == null) return;
    String? approvedDeviceId;
    try {
      final device = await ref.read(studentRepositoryProvider).device();
      if (device['attendanceDeviceApproved'] == true) {
        approvedDeviceId = (device['activeDevice'] as Map?)?['id'] as String?;
      }
    } on ApiException catch (error) {
      if (error.statusCode != 401 && error.statusCode != 403) return;
      approvedDeviceId = null;
    } catch (_) {
      return;
    }
    if (mounted && ref.read(authProvider).user?.id == studentId) {
      ref.read(_approvedDeviceIdProvider.notifier).state = approvedDeviceId;
    }
  }

  Future<List<String>> _verifiedClasses(
    String studentId,
    String institutionId,
  ) async {
    const storage = FlutterSecureStorage();
    final cacheKey = 'ble.classes.$institutionId.$studentId';
    final cached = await storage.read(key: cacheKey);
    if (cached != null) {
      final data = jsonDecode(cached) as Map;
      final expiry = DateTime.tryParse(data['expiresAt'] as String? ?? '');
      if (expiry != null && expiry.isAfter(DateTime.now())) {
        return List<String>.from(data['classes'] as List);
      }
    }
    final profile = await ref.read(studentRepositoryProvider).profile();
    if (ref.read(authProvider).user?.id != studentId) return [];
    final enrollments = profile['enrollments'] as List? ?? [];
    final classes = enrollments
        .whereType<Map>()
        .map((item) => item['classId'])
        .whereType<String>()
        .toSet()
        .toList();
    await storage.write(
      key: cacheKey,
      value: jsonEncode({
        'classes': classes,
        'expiresAt': DateTime.now()
            .add(const Duration(hours: 4))
            .toUtc()
            .toIso8601String(),
      }),
    );
    return classes;
  }

  Future<void> _refreshDeviceStatus() async {
    try {
      final status = await BleAttendanceChannel.instance.getDeviceStatus();
      if (!mounted) return;
      setState(() {
        _deviceStatus = status;
        _loadingStatus = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingStatus = false;
        _feedbackKind = _FeedbackKind.error;
        _message =
            'Unable to check Bluetooth and Location settings. Please try again.';
      });
    }
  }

  void _listenForSessions() {
    _events ??= BleAttendanceChannel.instance.events.listen(
      (event) {
        if (!mounted) return;
        if (event.type == 'status') {
          final state = event.data['state']?.toString();
          if (state == 'scanComplete') {
            _availabilityTimer?.cancel();
            _availabilityTimer = null;
            _syncRadarAnimation(false);
            setState(() {
              _scanning = false;
              _feedbackKind = _FeedbackKind.info;
              _message = event.data['recognized'] != 0
                  ? 'Scan complete. Scan again to refresh nearby sessions.'
                  : event.data['malformed'] != 0
                  ? 'BluMark signal received, but its session code could not be read. Try scanning again.'
                  : event.data['received'] == 0
                  ? 'No Bluetooth signals received. Check Bluetooth and move closer to the teacher.'
                  : 'Bluetooth is working. No BluMark session was found.';
            });
          } else if (state == 'error') {
            _availabilityTimer?.cancel();
            _availabilityTimer = null;
            _syncRadarAnimation(false);
            setState(() {
              _scanning = false;
              _feedbackKind = _FeedbackKind.error;
              _message =
                  'Bluetooth scanning stopped (error ${event.data['errorCode'] ?? 'unknown'}).';
            });
          }
          return;
        }
        if (event.type != 'teacherFound') return;

        final sessionCode = event.data['sessionCode']?.toString();
        final deviceAddress = event.data['deviceAddress']?.toString();
        if (sessionCode == null ||
            sessionCode.isEmpty ||
            deviceAddress == null ||
            deviceAddress.isEmpty) {
          return;
        }
        final key = '$deviceAddress|$sessionCode';
        final isNewSession = !_sessions.containsKey(key);
        setState(() {
          _sessions[key] = {
            ...?_sessions[key],
            ...event.data,
            'lastSeen': DateTime.now(),
          };
        });
        if (isNewSession) {
          BleAttendanceChannel.log(
            'STUDENT',
            'Nearby teacher session discovered sessionCode=$sessionCode',
          );
        } else {
          final now = DateTime.now();
          final lastLogged = _lastDuplicateSessionLog[key];
          if (lastLogged == null ||
              now.difference(lastLogged) >= const Duration(seconds: 10)) {
            _lastDuplicateSessionLog[key] = now;
            BleAttendanceChannel.log(
              'STUDENT',
              'Duplicate advertisement folded into existing session card '
                  'sessionCode=$sessionCode',
            );
          }
        }
      },
      onError: (Object error) {
        BleAttendanceChannel.log(
          'STUDENT',
          'Scanner event stream failed: $error',
        );
        if (!mounted) return;
        _availabilityTimer?.cancel();
        _availabilityTimer = null;
        _syncRadarAnimation(false);
        setState(() {
          _scanning = false;
          _feedbackKind = _FeedbackKind.error;
          _message =
              'Bluetooth scanning stopped. Check Bluetooth and try again.';
        });
      },
    );
  }

  Future<void> _startScanning({bool rescan = false}) async {
    if (_scanBusy || _submittingKey != null) {
      BleAttendanceChannel.log(
        'STUDENT',
        'Scan start ignored because another scan operation is in progress',
      );
      return;
    }
    BleAttendanceChannel.log(
      'STUDENT',
      'Start scanning requested rescan=$rescan currentlyScanning=$_scanning',
    );
    setState(() {
      _scanBusy = true;
      _message = null;
      _feedbackKind = _FeedbackKind.info;
    });

    try {
      if (rescan && _scanning) {
        await BleAttendanceChannel.instance.stopStudentScan();
        if (!mounted) return;
        _syncRadarAnimation(false);
        setState(() {
          _scanning = false;
          _sessions.clear();
        });
      }

      final permitted = await BleAttendanceChannel.instance
          .requestPermissions();
      if (!mounted) return;
      if (!permitted) {
        BleAttendanceChannel.log(
          'STUDENT',
          'Scan not started: permissions denied',
        );
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message = 'Bluetooth permission is required to scan.';
        });
        return;
      }

      final status = await BleAttendanceChannel.instance.getDeviceStatus();
      if (!mounted) return;
      setState(() {
        _deviceStatus = status;
        _loadingStatus = false;
      });
      if (status['bluetoothOn'] != true) {
        BleAttendanceChannel.log(
          'STUDENT',
          'Scan not started: Bluetooth is off',
        );
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message = 'Turn on Bluetooth to find nearby sessions.';
        });
        return;
      }
      if (status['locationRequired'] == true && status['locationOn'] != true) {
        BleAttendanceChannel.log(
          'STUDENT',
          'Scan not started: Location services are required and disabled',
        );
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message =
              'Turn on Location services to scan for Bluetooth sessions on this Android version.';
        });
        return;
      }

      _listenForSessions();
      await BleAttendanceChannel.instance.startStudentScan();
      BleAttendanceChannel.log(
        'STUDENT',
        'Scanning started from Nearby Sessions',
      );
      if (!mounted) return;
      _syncRadarAnimation(true);
      setState(() {
        _scanning = true;
        _feedbackKind = _FeedbackKind.info;
        _message = 'Scanning for nearby teacher sessions.';
      });
      _availabilityTimer ??= Timer.periodic(const Duration(seconds: 3), (_) {
        if (mounted && _scanning) setState(() {});
      });
    } catch (error) {
      BleAttendanceChannel.log('STUDENT', 'Could not start scanning: $error');
      if (mounted) {
        _syncRadarAnimation(false);
        setState(() {
          _scanning = false;
          _feedbackKind = _FeedbackKind.error;
          _message =
              'Could not start scanning. Check Bluetooth and its permissions, then try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _scanBusy = false);
    }
  }

  Future<void> _stopScanning() async {
    if (_scanBusy || !_scanning) {
      BleAttendanceChannel.log(
        'STUDENT',
        'Scan stop ignored scanBusy=$_scanBusy scanning=$_scanning',
      );
      return;
    }
    BleAttendanceChannel.log('STUDENT', 'Stop scanning requested by student');
    setState(() => _scanBusy = true);
    try {
      await BleAttendanceChannel.instance.stopStudentScan();
      if (mounted) {
        _availabilityTimer?.cancel();
        _availabilityTimer = null;
        _syncRadarAnimation(false);
        setState(() {
          _scanning = false;
          _feedbackKind = _FeedbackKind.info;
          _message = 'Scanning stopped.';
        });
      }
    } catch (error) {
      BleAttendanceChannel.log('STUDENT', 'Could not stop scanning: $error');
      if (mounted) {
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message = 'Could not stop scanning. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _scanBusy = false);
    }
  }

  Future<void> _refresh() async {
    await Future.wait([_refreshDeviceStatus(), _refreshDeviceApproval()]);
    if (!mounted) return;
    await _startScanning(rescan: _scanning);
  }

  Future<void> _openBluetoothFlow() async {
    try {
      if (_deviceStatus['bluetoothPermissionGranted'] != true) {
        final granted = await BleAttendanceChannel.instance
            .requestPermissions();
        if (!granted) {
          if (mounted) {
            setState(() {
              _feedbackKind = _FeedbackKind.error;
              _message = 'Bluetooth permission is required for attendance.';
            });
          }
          return;
        }
      }
      await BleAttendanceChannel.instance.openBluetoothSettings();
      await _refreshDeviceStatus();
    } catch (error) {
      if (mounted) {
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message = 'Open Bluetooth settings on your phone and try again.';
        });
      }
    }
  }

  Future<void> _openLocationFlow() async {
    try {
      if (_deviceStatus['locationRequired'] == true &&
          _deviceStatus['locationPermissionGranted'] != true) {
        final granted = await BleAttendanceChannel.instance
            .requestPermissions();
        if (!granted) {
          if (mounted) {
            setState(() {
              _feedbackKind = _FeedbackKind.error;
              _message =
                  'Location permission is required on this Android version.';
            });
          }
          return;
        }
      }
      await BleAttendanceChannel.instance.openLocationSettings();
      await _refreshDeviceStatus();
    } catch (error) {
      if (mounted) {
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message = 'Open Location settings on your phone and try again.';
        });
      }
    }
  }

  Future<void> _markAttendance(String key, Map<String, dynamic> session) async {
    if (_submittingKey != null ||
        _scanBusy ||
        ref.read(_submittedSessionsProvider).contains(key)) {
      return;
    }
    final registeredDeviceId = ref.read(_approvedDeviceIdProvider);
    if (registeredDeviceId == null) {
      setState(() {
        _feedbackKind = _FeedbackKind.error;
        _message = 'Use an approved device to mark attendance.';
      });
      return;
    }
    final user = ref.read(authProvider).user;
    final deviceAddress = session['deviceAddress']?.toString();
    final sessionCode = session['sessionCode']?.toString();
    final expiresAt = _readEndTime(session);
    final lastSeen = session['lastSeen'];
    final isStale =
        lastSeen is! DateTime ||
        DateTime.now().difference(lastSeen) > const Duration(seconds: 8);

    BleAttendanceChannel.log(
      'STUDENT',
      'Mark Attendance tapped sessionCode=${sessionCode ?? '<missing>'}',
    );
    if (deviceAddress == null ||
        sessionCode == null ||
        !_scanning ||
        isStale ||
        (expiresAt != null && !expiresAt.isAfter(DateTime.now()))) {
      if (expiresAt != null && !expiresAt.isAfter(DateTime.now())) {
        BleAttendanceChannel.log(
          'STUDENT',
          'Expired session cannot be marked sessionCode=${sessionCode ?? '<missing>'}',
        );
      } else if (isStale) {
        BleAttendanceChannel.log(
          'STUDENT',
          'Attendance request blocked: session advertisement is stale '
              'sessionCode=${sessionCode ?? '<missing>'}',
        );
      } else {
        BleAttendanceChannel.log(
          'STUDENT',
          'Attendance request blocked: scanning or session details unavailable '
              'sessionCode=${sessionCode ?? '<missing>'}',
        );
      }
      setState(() {
        _feedbackKind = _FeedbackKind.error;
        _message =
            'This session is no longer available. Rescan to verify it is still active.';
      });
      return;
    }

    setState(() {
      _submittingKey = key;
      _message = null;
      _feedbackKind = _FeedbackKind.info;
    });
    try {
      if (BleAttendanceChannel.verifiedMode) {
        if (user == null)
          throw StateError('Sign in to mark verified attendance.');
        final classes = await _verifiedClasses(user.id, user.institutionId);
        if (!mounted || ref.read(authProvider).user?.id != user.id) return;
        await BleAttendanceChannel.instance.submitVerifiedStudentAttendance(
          address: deviceAddress,
          sessionCode: sessionCode,
          deviceId: registeredDeviceId,
          studentId: user.id,
          institutionId: user.institutionId,
          classIds: classes,
        );
      } else {
        await BleAttendanceChannel.instance.submitStudentAttendance(
          deviceAddress: deviceAddress,
          sessionCode: sessionCode,
          registeredDeviceId: registeredDeviceId,
        );
      }
      BleAttendanceChannel.log(
        'STUDENT',
        'Attendance request submitted to native BLE client '
            'sessionCode=$sessionCode',
      );
      if (mounted && ref.read(authProvider).user?.id == user?.id) {
        final submitted = ref.read(_submittedSessionsProvider.notifier);
        submitted.state = {...submitted.state, key};
        setState(() {
          _feedbackKind = _FeedbackKind.sent;
          _message = BleAttendanceChannel.verifiedMode
              ? 'Your teacher saved the check-in. Server confirmation is pending.'
              : 'Attendance request sent. Check Attendance after your teacher saves the session.';
        });
      }
    } catch (error) {
      BleAttendanceChannel.log(
        'STUDENT',
        'Attendance request failed sessionCode=$sessionCode error=$error',
      );
      if (mounted) {
        setState(() {
          _feedbackKind = _FeedbackKind.error;
          _message = BleAttendanceChannel.verifiedMode
              ? (error is PlatformException ? error.message : null) ??
                    'Could not verify attendance. Check your class, device approval and session code.'
              : 'Could not send attendance. Move closer to your teacher and try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _submittingKey = null);
    }
  }

  DateTime? _readEndTime(Map<String, dynamic> session) {
    final raw = session['expiresAt'] ?? session['endsAt'] ?? session['endTime'];
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw)?.toLocal();
    if (raw is num) {
      final milliseconds = raw > 1000000000000
          ? raw.toInt()
          : raw.toInt() * 1000;
      return DateTime.fromMillisecondsSinceEpoch(milliseconds);
    }
    return null;
  }

  String _formatEndTime(DateTime endTime) {
    final hour = endTime.hour % 12 == 0 ? 12 : endTime.hour % 12;
    final suffix = endTime.hour < 12 ? 'AM' : 'PM';
    return '${endTime.day}/${endTime.month} · $hour:${endTime.minute.toString().padLeft(2, '0')} $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final submitted = ref.watch(_submittedSessionsProvider);
    final deviceApproved = ref.watch(_approvedDeviceIdProvider) != null;
    final entries =
        _sessions.entries.where((entry) {
          final session = entry.value;
          final query = _searchQuery.trim().toLowerCase();
          return query.isEmpty ||
              session['sessionCode'].toString().toLowerCase().contains(query) ||
              session['deviceName'].toString().toLowerCase().contains(query);
        }).toList()..sort((a, b) {
          final aRssi = a.value['rssi'] is num ? a.value['rssi'] as num : -999;
          final bRssi = b.value['rssi'] is num ? b.value['rssi'] as num : -999;
          return bRssi.compareTo(aRssi);
        });

    final bluetoothOn = _deviceStatus['bluetoothOn'] == true;
    final bluetoothPerm = _deviceStatus['bluetoothPermissionGranted'] != false;
    final locationRequired = _deviceStatus['locationRequired'] == true;
    final locationOn = _deviceStatus['locationOn'] == true;
    final locationPerm = _deviceStatus['locationPermissionGranted'] == true;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Nearby attendance'),
        automaticallyImplyLeading: !widget.embedded,
        actions: [
          IconButton(
            tooltip: 'Refresh status and rescan',
            onPressed: _scanBusy || _submittingKey != null ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                // Compact Bluetooth, Location & Device approval header
                Row(
                  children: [
                    Expanded(
                      child: _StatusTile(
                        icon: Icons.bluetooth_rounded,
                        title: 'Bluetooth',
                        detail: _loadingStatus
                            ? 'Checking…'
                            : bluetoothOn
                            ? 'Ready'
                            : !bluetoothPerm
                            ? 'Permission needed'
                            : 'Turned off',
                        active: bluetoothOn,
                        onTap: _submittingKey == null
                            ? _openBluetoothFlow
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatusTile(
                        icon: Icons.location_on_rounded,
                        title: 'Location',
                        detail: _loadingStatus
                            ? 'Checking…'
                            : locationRequired && !locationPerm
                            ? 'Permission needed'
                            : locationOn
                            ? 'On'
                            : locationRequired
                            ? 'Required'
                            : 'Off',
                        active: !locationRequired || locationOn,
                        onTap: _submittingKey == null
                            ? _openLocationFlow
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: deviceApproved ? palette.green : palette.amber,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        deviceApproved
                            ? Icons.verified_user_rounded
                            : Icons.phonelink_lock_outlined,
                        size: 17,
                        color: deviceApproved
                            ? palette.success
                            : palette.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          deviceApproved
                              ? 'Approved attendance device verified'
                              : 'Register and verify your device before marking attendance.',
                          style: StudentTypography.secondaryInfo.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: deviceApproved
                                ? palette.success
                                : palette.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Central Bluetooth Radar Visualization
                _RadarVisualizationCard(
                  scanning: _scanning,
                  bluetoothOn: bluetoothOn,
                  loadingStatus: _loadingStatus,
                  sessionCount: entries.length,
                  hasSent: submitted.isNotEmpty,
                  controller: _radarController,
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  _FeedbackBanner(message: _message!, kind: _feedbackKind),
                ],
                const SizedBox(height: 16),
                StudentSectionTitle(
                  title: 'Discovered sessions',
                  subtitle: entries.isNotEmpty
                      ? '${entries.length} nearby ${entries.length == 1 ? 'session' : 'sessions'}'
                      : 'Filter by teacher session code',
                ),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Enter session code',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear code',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 14),
                if (entries.isEmpty)
                  _EmptySessions(
                    scanning: _scanning,
                    hasSearch: _searchQuery.trim().isNotEmpty,
                    bluetoothOn: bluetoothOn,
                  )
                else
                  ...entries.map((entry) {
                    final endTime = _readEndTime(entry.value);
                    final lastSeen = entry.value['lastSeen'];
                    final recentlySeen =
                        lastSeen is DateTime &&
                        DateTime.now().difference(lastSeen) <=
                            const Duration(seconds: 8);
                    final expired =
                        endTime != null && !endTime.isAfter(DateTime.now());
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: StudentBleAttendanceCard(
                        sessionCode:
                            entry.value['sessionCode']?.toString() ?? '—',
                        deviceName:
                            entry.value['deviceName']?.toString() ??
                            'BluMark teacher',
                        rssi: entry.value['rssi'] is num
                            ? (entry.value['rssi'] as num).toInt()
                            : null,
                        endTime: endTime == null
                            ? 'Unavailable'
                            : _formatEndTime(endTime),
                        expired: expired,
                        isSubmitting: _submittingKey == entry.key,
                        submitted: submitted.contains(entry.key),
                        canMark:
                            deviceApproved &&
                            _submittingKey == null &&
                            !_scanBusy &&
                            _scanning &&
                            recentlySeen &&
                            !expired,
                        onMark: () => _markAttendance(entry.key, entry.value),
                      ),
                    );
                  }),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _scanBusy || _submittingKey != null
                    ? null
                    : _scanning
                    ? _stopScanning
                    : _startScanning,
                style: FilledButton.styleFrom(
                  backgroundColor: _scanning ? palette.error : palette.button,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _scanBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        _scanning
                            ? Icons.stop_circle_outlined
                            : Icons.bluetooth_searching_rounded,
                      ),
                label: Text(
                  _scanBusy
                      ? 'Please wait…'
                      : _scanning
                      ? 'Stop scanning'
                      : 'Start scanning',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarVisualizationCard extends StatelessWidget {
  const _RadarVisualizationCard({
    required this.scanning,
    required this.bluetoothOn,
    required this.loadingStatus,
    required this.sessionCount,
    required this.hasSent,
    required this.controller,
  });

  final bool scanning;
  final bool bluetoothOn;
  final bool loadingStatus;
  final int sessionCount;
  final bool hasSent;
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final (headline, subtext, coreColor, icon) = scanning
        ? (
            sessionCount > 0
                ? 'Active sessions nearby'
                : 'Scanning for teacher sessions…',
            'Keep Bluetooth on and stay near your teacher’s device.',
            palette.teal,
            Icons.bluetooth_searching_rounded,
          )
        : !loadingStatus && !bluetoothOn
        ? (
            'Bluetooth is off',
            'Enable Bluetooth above before starting a scan.',
            palette.error,
            Icons.bluetooth_disabled_rounded,
          )
        : hasSent
        ? (
            'Attendance request sent',
            'Your attendance record updates once your teacher saves the session.',
            palette.info,
            Icons.mark_email_read_outlined,
          )
        : (
            'Ready to discover sessions',
            'Tap Start scanning when your teacher opens class attendance.',
            palette.primary,
            Icons.radar_rounded,
          );

    return StudentSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      radius: 20,
      child: Column(
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (scanning && !disableAnimations)
                  AnimatedBuilder(
                    animation: controller,
                    builder: (context, _) {
                      return CustomPaint(
                        size: const Size(120, 120),
                        painter: _RadarPainter(
                          progress: controller.value,
                          color: studentSignature,
                        ),
                      );
                    },
                  )
                else
                  Container(
                    width: 102,
                    height: 102,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: coreColor.withValues(alpha: 0.16),
                        width: 1.5,
                      ),
                    ),
                  ),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: scanning ? palette.header : null,
                    color: scanning ? null : coreColor.withValues(alpha: 0.12),
                    boxShadow: scanning
                        ? [
                            BoxShadow(
                              color: studentSignature.withValues(alpha: 0.35),
                              blurRadius: 16,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    icon,
                    size: 30,
                    color: scanning ? Colors.white : coreColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            textAlign: TextAlign.center,
            style: StudentTypography.cardTitle.copyWith(
              fontSize: 16,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtext,
            textAlign: TextAlign.center,
            style: StudentTypography.secondaryInfo.copyWith(
              color: palette.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;
    for (var i = 0; i < 2; i++) {
      final p = (progress + i * 0.5) % 1.0;
      final radius = 32 + (maxRadius - 32) * p;
      final opacity = (1.0 - p).clamp(0.0, 1.0) * 0.45;
      final paint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({required this.message, required this.kind});

  final String message;
  final _FeedbackKind kind;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final (bg, fg, icon) = switch (kind) {
      _FeedbackKind.sent => (
        palette.lightBlue,
        palette.info,
        Icons.mark_email_read_outlined,
      ),
      _FeedbackKind.error => (
        palette.rose,
        palette.error,
        Icons.error_outline_rounded,
      ),
      _FeedbackKind.info => (
        palette.secondarySurface.withValues(alpha: 0.6),
        palette.primary,
        Icons.info_outline_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return StudentSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      radius: 15,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: active ? palette.green : palette.field,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: active ? palette.success : palette.textMuted,
              size: 19,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.cardTitle.copyWith(
                    color: palette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: palette.textMuted, size: 18),
        ],
      ),
    );
  }
}

class _EmptySessions extends StatelessWidget {
  const _EmptySessions({
    required this.scanning,
    required this.hasSearch,
    required this.bluetoothOn,
  });

  final bool scanning;
  final bool hasSearch;
  final bool bluetoothOn;

  @override
  Widget build(BuildContext context) {
    if (hasSearch) {
      return const StudentEmptyCard(
        icon: Icons.search_off_rounded,
        title: 'No matching session code',
        message: 'Check the code provided by your teacher or clear the filter.',
      );
    }
    if (!bluetoothOn) {
      return const StudentEmptyCard(
        icon: Icons.bluetooth_disabled_rounded,
        title: 'Bluetooth is turned off',
        message: 'Turn on Bluetooth to discover nearby attendance sessions.',
      );
    }
    return StudentEmptyCard(
      icon: scanning
          ? Icons.bluetooth_searching_rounded
          : Icons.bluetooth_rounded,
      title: scanning ? 'Searching nearby…' : 'No sessions discovered yet',
      message: scanning
          ? 'Stay close to your teacher’s device while scanning.'
          : 'Tap Start scanning when your teacher opens an attendance session.',
    );
  }
}
