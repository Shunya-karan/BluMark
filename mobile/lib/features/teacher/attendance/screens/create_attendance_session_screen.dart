import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/ble/ble_attendance_channel.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class CreateAttendanceSessionScreen extends ConsumerStatefulWidget {
  const CreateAttendanceSessionScreen({super.key});

  @override
  ConsumerState<CreateAttendanceSessionScreen> createState() =>
      _CreateAttendanceSessionScreenState();
}

class _CreateAttendanceSessionScreenState
    extends ConsumerState<CreateAttendanceSessionScreen> {
  static const _quickDurations = [15, 30, 45, 60, 90, 120];
  static const _allDurations = [15, 30, 45, 60, 90, 120, 180, 240];

  String? _selectedClassId;
  String? _selectedClassSubjectId;
  String? _timetableSlotId;
  bool _appliedRouteArgs = false;
  int _durationMinutes = 30;
  bool _enableBle = true;
  bool _isLoading = false;
  DateTime _deviceTime = DateTime.now();
  Map<String, dynamic> _deviceStatus = const {};
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _deviceTime = DateTime.now());
    });
    unawaited(_refreshDeviceStatus());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_appliedRouteArgs) return;
    _appliedRouteArgs = true;
    final state = GoRouterState.of(context);
    final query = state.uri.queryParameters;
    final extra = state.extra is Map ? state.extra as Map : const {};
    final initialCsId =
        query['classSubjectId'] ?? extra['classSubjectId']?.toString();
    final initialSlotId =
        query['timetableSlotId'] ?? extra['timetableSlotId']?.toString();
    if (initialCsId != null && initialCsId.isNotEmpty) {
      _selectedClassSubjectId = initialCsId;
    }
    if (initialSlotId != null && initialSlotId.isNotEmpty) {
      _timetableSlotId = initialSlotId;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _refreshDeviceStatus() async {
    try {
      final status = await BleAttendanceChannel.instance.getDeviceStatus();
      if (mounted) setState(() => _deviceStatus = status);
    } catch (_) {
      // Ignore in non-Android test environments.
    }
  }

  Future<void> _requestBlePermissions() async {
    try {
      final granted = await BleAttendanceChannel.instance.requestPermissions(
        role: 'TEACHER',
      );
      await _refreshDeviceStatus();
      if (!mounted) return;
      if (!granted) {
        showTeacherSnackBar(
          context,
          message: 'Bluetooth permission is required for nearby attendance.',
          isError: true,
        );
      } else {
        showTeacherSnackBar(
          context,
          message: 'Bluetooth permission granted.',
          isSuccess: true,
        );
      }
    } catch (error) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: 'Could not request Bluetooth permission: $error',
          isError: true,
        );
      }
    }
  }

  Future<void> _openBluetoothSettings() async {
    try {
      await BleAttendanceChannel.instance.openBluetoothSettings();
      await _refreshDeviceStatus();
    } catch (error) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: 'Unable to open Bluetooth settings: $error',
          isError: true,
        );
      }
    }
  }

  Future<void> _createSession(String classSubjectId) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _deviceTime = DateTime.now();
    });

    try {
      final payload = <String, dynamic>{
        'classSubjectId': classSubjectId,
        'durationMinutes': _durationMinutes,
        if (_timetableSlotId != null &&
            _timetableSlotId!.isNotEmpty &&
            classSubjectId == _selectedClassSubjectId)
          'timetableSlotId': _timetableSlotId,
      };
      BleAttendanceChannel.log(
        'TEACHER',
        'Creating attendance session; durationMinutes=$_durationMinutes '
            'enableBle=$_enableBle',
      );
      final response = await ref
          .read(teacherRepositoryProvider)
          .createAttendanceSession(payload);

      if (!mounted) return;
      final session = response['session'];
      final sessionId =
          response['id'] ??
          (session is Map ? session['id'] : null) ??
          response['_id'];
      if (sessionId == null) {
        showTeacherSnackBar(
          context,
          message: 'Session created, but no session ID was returned.',
          isError: true,
        );
        return;
      }

      ref.invalidate(teacherAttendanceHistoryProvider);
      ref.invalidate(teacherActiveBackendSessionProvider);
      ref.invalidate(teacherDashboardProvider);

      context.pushReplacement(
        '/teacher/attendance/active/$sessionId',
        extra: {'enableBle': _enableBle},
      );
    } catch (error) {
      BleAttendanceChannel.log(
        'TEACHER',
        'Session creation failed: $error',
      );
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(
            error,
            'Could not start the attendance session.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> _assignments(Object? value) {
    final list = value is List
        ? value
        : value is Map && value['data'] is List
        ? value['data'] as List
        : value is Map && value['subjects'] is List
        ? value['subjects'] as List
        : const [];
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => _assignmentId(item).isNotEmpty)
        .toList();
  }

  String _assignmentId(Map<String, dynamic> assignment) =>
      assignment['id']?.toString() ??
      assignment['_id']?.toString() ??
      assignment['classSubjectId']?.toString() ??
      '';

  String _classId(Map<String, dynamic> assignment) {
    final schoolClass = assignment['schoolClass'];
    return (schoolClass is Map ? schoolClass['id']?.toString() : null) ??
        assignment['classId']?.toString() ??
        '';
  }

  String _classLabel(Map<String, dynamic> assignment) {
    final schoolClass = assignment['schoolClass'];
    if (schoolClass is! Map) return 'Class';
    final name = teacherDisplayName(
      teacherString(schoolClass['name'], 'Class'),
    );
    final division = teacherString(
      schoolClass['division'] ?? schoolClass['section'],
    );
    return division.isEmpty ? name : '$name ($division)';
  }

  String _subjectLabel(Map<String, dynamic> assignment) {
    final subject = assignment['subject'];
    if (subject is! Map) return 'Subject';
    final name = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final code = teacherString(subject['code']);
    return code.isEmpty ? name : '$name ($code)';
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final subjectsAsync = ref.watch(teacherSubjectsProvider);

    return TeacherSubpageScaffold(
      title: 'Start Attendance',
      subtitle: 'Configure class, duration & Bluetooth mode',
      body: subjectsAsync.when(
        data: (data) {
          final assignments = _assignments(data);
          if (assignments.isEmpty) {
            return Padding(
              padding: pageInsets(context),
              child: Center(
                child: TeacherEmptyState(
                  icon: Icons.school_outlined,
                  title: 'No assigned classes',
                  message:
                      'You do not have any class-subject assignments available yet.',
                  actionLabel: 'Refresh assignments',
                  onAction: () => ref.invalidate(teacherSubjectsProvider),
                ),
              ),
            );
          }

          final classes = <String, Map<String, dynamic>>{};
          for (final assignment in assignments) {
            final id = _classId(assignment);
            if (id.isNotEmpty) classes.putIfAbsent(id, () => assignment);
          }

          // Match pre-selected classSubjectId from Timetable / Class Details if present.
          if (_selectedClassId == null && _selectedClassSubjectId != null) {
            final match = assignments.where(
              (a) => _assignmentId(a) == _selectedClassSubjectId,
            );
            if (match.isNotEmpty) {
              _selectedClassId = _classId(match.first);
            }
          }

          final selectedClassId = classes.containsKey(_selectedClassId)
              ? _selectedClassId!
              : classes.keys.first;
          final classAssignments = assignments
              .where((assignment) => _classId(assignment) == selectedClassId)
              .toList();
          final selectedAssignmentMap = classAssignments.firstWhere(
            (a) => _assignmentId(a) == _selectedClassSubjectId,
            orElse: () => classAssignments.first,
          );
          final selectedAssignmentId = _assignmentId(selectedAssignmentMap);

          final permGranted = _deviceStatus['bluetoothPermissionGranted'] == true;
          final btOn = _deviceStatus['bluetoothOn'] == true;
          final bleReady = permGranted && btOn;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              isCompactPhone(context) ? 14 : 18,
              12,
              isCompactPhone(context) ? 14 : 18,
              32,
            ),
            children: [
              TeacherGradientCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.sensors_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Attendance stays editable while the session runs and before you save final records.',
                        style: TeacherTypography.body.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Class & Subject',
                      style: TeacherTypography.sectionHeading.copyWith(
                        fontSize: 16,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Class',
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedClassId,
                      isExpanded: true,
                      items: classes.entries
                          .map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(
                                _classLabel(entry.value),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isLoading
                          ? null
                          : (value) {
                              if (value == null) return;
                              final firstSubject = assignments.firstWhere(
                                (a) => _classId(a) == value,
                              );
                              setState(() {
                                _selectedClassId = value;
                                _selectedClassSubjectId = _assignmentId(
                                  firstSubject,
                                );
                                _timetableSlotId = null;
                              });
                            },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Subject',
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedAssignmentId,
                      isExpanded: true,
                      items: classAssignments
                          .map(
                            (assignment) => DropdownMenuItem(
                              value: _assignmentId(assignment),
                              child: Text(
                                _subjectLabel(assignment),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isLoading
                          ? null
                          : (value) => setState(() {
                              _selectedClassSubjectId = value;
                              if (value != selectedAssignmentId) {
                                _timetableSlotId = null;
                              }
                            }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Session Duration',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TeacherTypography.sectionHeading.copyWith(
                              fontSize: 16,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$_durationMinutes min',
                          style: TeacherTypography.cardHeading.copyWith(
                            color: palette.primaryAction,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final mins in _quickDurations)
                          TeacherFilterChip(
                            label: '${mins}m',
                            selected: _durationMinutes == mins,
                            onTap: () {
                              if (!_isLoading) {
                                setState(() => _durationMinutes = mins);
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _durationMinutes,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Exact duration',
                      ),
                      items: _allDurations
                          .map(
                            (d) => DropdownMenuItem(
                              value: d,
                              child: Text('$d minutes'),
                            ),
                          )
                          .toList(),
                      onChanged: _isLoading
                          ? null
                          : (value) => setState(
                              () => _durationMinutes = value ?? _durationMinutes,
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attendance Mode',
                      style: TeacherTypography.sectionHeading.copyWith(
                        fontSize: 16,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ModeOption(
                      title: 'Bluetooth + teacher controls',
                      subtitle:
                          'Broadcast session code over BLE and manage roster manually.',
                      icon: Icons.bluetooth_searching_rounded,
                      selected: _enableBle,
                      palette: palette,
                      onTap: _isLoading
                          ? null
                          : () => setState(() => _enableBle = true),
                    ),
                    const SizedBox(height: 10),
                    _ModeOption(
                      title: 'Teacher controls only',
                      subtitle:
                          'Mark Present, Absent, Late, or Excused manually without BLE.',
                      icon: Icons.fact_check_outlined,
                      selected: !_enableBle,
                      palette: palette,
                      onTap: _isLoading
                          ? null
                          : () => setState(() => _enableBle = false),
                    ),
                    if (_enableBle) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: bleReady ? palette.greenTint : palette.amberTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  bleReady
                                      ? Icons.check_circle_rounded
                                      : Icons.warning_amber_rounded,
                                  size: 18,
                                  color: bleReady
                                      ? palette.success
                                      : palette.warning,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    bleReady
                                        ? 'Bluetooth & permissions ready'
                                        : !permGranted
                                        ? 'Bluetooth permission needed'
                                        : 'Bluetooth is turned off',
                                    style: TeacherTypography.supporting.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!bleReady) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (!permGranted)
                                    OutlinedButton(
                                      onPressed: _requestBlePermissions,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(44, 38),
                                      ),
                                      child: const Text('Grant permission'),
                                    ),
                                  if (!btOn)
                                    OutlinedButton(
                                      onPressed: _openBluetoothSettings,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(44, 38),
                                      ),
                                      child: const Text('Bluetooth settings'),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(14),
                color: palette.tealTint,
                borderColor: palette.brandAccent.withValues(alpha: 0.35),
                elevated: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Session Summary',
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.primaryAction,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_classLabel(selectedAssignmentMap)} · ${_subjectLabel(selectedAssignmentMap)}',
                      style: TeacherTypography.cardHeading.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_durationMinutes minutes · ${_enableBle ? 'Bluetooth + manual' : 'Manual only'} · ${teacherDate(_deviceTime)} ${teacherTime(_deviceTime)}',
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => unawaited(_createSession(selectedAssignmentId)),
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    _isLoading ? 'Starting session…' : 'Start Session',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Session expiry and code generation are managed securely by the BluMark server.',
                textAlign: TextAlign.center,
                style: TeacherTypography.supporting.copyWith(
                  fontSize: 11.5,
                  color: palette.textMuted,
                ),
              ),
            ],
          );
        },
        loading: () => const TeacherListSkeleton(itemCount: 4),
        error: (error, _) => Padding(
          padding: pageInsets(context),
          child: Center(
            child: TeacherErrorState(
              message: teacherFriendlyError(
                error,
                'Could not load your assigned classes and subjects.',
              ),
              onRetry: () => ref.invalidate(teacherSubjectsProvider),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final TeacherPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? palette.tealTint : palette.field,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.primaryAction : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? palette.primaryAction : palette.textSecondary,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TeacherTypography.cardHeading.copyWith(
                      fontSize: 14.5,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? palette.primaryAction : palette.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
