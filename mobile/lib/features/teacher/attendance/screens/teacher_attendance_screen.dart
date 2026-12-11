import '../../../attendance_corrections/correction_repository.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/ble/ble_attendance_channel.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_bottom_navigation.dart';
import '../../presentation/widgets/teacher_navigation_drawer.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class TeacherAttendanceScreen extends ConsumerStatefulWidget {
  const TeacherAttendanceScreen({super.key});

  @override
  ConsumerState<TeacherAttendanceScreen> createState() =>
      _TeacherAttendanceScreenState();
}

class _TeacherAttendanceScreenState
    extends ConsumerState<TeacherAttendanceScreen> {
  Map<String, dynamic> _bleStatus = const {};
  bool _checkingBle = true;

  @override
  void initState() {
    super.initState();
    unawaited(_checkBle());
  }

  Future<void> _checkBle() async {
    try {
      final status = await BleAttendanceChannel.instance.getDeviceStatus();
      if (mounted) {
        setState(() {
          _bleStatus = status;
          _checkingBle = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _checkingBle = false);
      }
    }
  }

  Future<void> _fixBle() async {
    try {
      if (_bleStatus['bluetoothPermissionGranted'] != true) {
        await BleAttendanceChannel.instance.requestPermissions(role: 'TEACHER');
      } else if (_bleStatus['bluetoothOn'] != true) {
        await BleAttendanceChannel.instance.openBluetoothSettings();
      }
    } catch (_) {
      // Ignore unavailable platform channels in non-Android environments.
    }
    await _checkBle();
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final historyAsync = ref.watch(teacherAttendanceHistoryProvider);

    final pending = ref.watch(teacherPendingCorrectionsProvider).valueOrNull;
    final btOn = _bleStatus['bluetoothOn'] == true;
    final permGranted = _bleStatus['bluetoothPermissionGranted'] == true;
    final bleReady = btOn && permGranted;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text(
          'Attendance',
          style: TeacherTypography.largePageTitle.copyWith(
            fontSize: 22,
            color: palette.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Attendance reports',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => context.push('/teacher/attendance/reports'),
          ),
          IconButton(
            tooltip: 'Session recovery',
            icon: const Icon(Icons.sync_problem_outlined),
            onPressed: () => context.push('/teacher/attendance/recovery'),
          ),
          IconButton(
            tooltip: pending == null
                ? 'Attendance requests'
                : 'Attendance requests, $pending pending',
            onPressed: () async {
              await context.push('/teacher/attendance/correction-requests');
              if (mounted) ref.invalidate(teacherPendingCorrectionsProvider);
            },
            icon: Badge(
              isLabelVisible: pending != null && pending > 0,
              label: Text(pending.toString()),
              child: const Icon(Icons.assignment_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Attendance history',
            onPressed: () => context.push('/teacher/attendance/history'),
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: RefreshIndicator(
          color: palette.primaryAction,
          onRefresh: () async {
            ref.invalidate(teacherAttendanceHistoryProvider);
            ref.invalidate(teacherActiveBackendSessionProvider);
            await _checkBle();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isCompactPhone(context) ? 14 : 16,
              12,
              isCompactPhone(context) ? 14 : 16,
              24,
            ),
            children: [
              const TeacherResumeSessionBanner(),
              TeacherGradientCard(
                padding: const EdgeInsets.all(20),
                onTap: () => context.push('/teacher/attendance/create'),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.bluetooth_searching_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create Attendance Session',
                            style: TeacherTypography.sectionHeading.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pick a class and subject, set duration, and broadcast over Bluetooth LE.',
                            style: TeacherTypography.supporting.copyWith(
                              color: Colors.white.withValues(alpha: 0.88),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(14),
                onTap: bleReady ? null : _fixBle,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _checkingBle
                            ? palette.neutralTint
                            : bleReady
                            ? palette.greenTint
                            : palette.amberTint,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        bleReady
                            ? Icons.bluetooth_connected_rounded
                            : Icons.bluetooth_disabled_rounded,
                        size: 20,
                        color: _checkingBle
                            ? palette.textSecondary
                            : bleReady
                            ? palette.success
                            : palette.warning,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _checkingBle
                                ? 'Checking Bluetooth readiness…'
                                : bleReady
                                ? 'Bluetooth ready for sessions'
                                : !permGranted
                                ? 'Bluetooth permission required'
                                : 'Bluetooth is turned off',
                            style: TeacherTypography.cardHeading.copyWith(
                              fontSize: 14.5,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            bleReady
                                ? 'Device permissions and adapter are active'
                                : 'Tap to grant permissions or open Bluetooth settings',
                            style: TeacherTypography.supporting.copyWith(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!bleReady && !_checkingBle)
                      Icon(
                        Icons.settings_outlined,
                        size: 18,
                        color: palette.primaryAction,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                onTap: () => context.push('/teacher/attendance/history'),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.tealTint,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.history_rounded,
                        color: palette.primaryAction,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Attendance History',
                            style: TeacherTypography.cardHeading.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Review completed sessions and update student records',
                            style: TeacherTypography.supporting.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: palette.textSecondary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              TeacherSectionHeading(
                title: 'Recent sessions',
                actionLabel: 'View all',
                onAction: () => context.push('/teacher/attendance/history'),
              ),
              const SizedBox(height: 10),
              historyAsync.when(
                data: (data) {
                  final sessions = teacherMaps(
                    data['sessions'] ?? data['history'] ?? data['data'],
                  );
                  if (sessions.isEmpty) {
                    return const TeacherEmptyState(
                      icon: Icons.fact_check_outlined,
                      title: 'No attendance sessions yet',
                      message:
                          'Sessions you start will appear here with quick access to attendance records.',
                    );
                  }
                  final preview = sessions.take(5).toList();
                  return Column(
                    children: [
                      for (var i = 0; i < preview.length; i++) ...[
                        _RecentSessionTile(
                          session: preview[i],
                          palette: palette,
                        ),
                        if (i < preview.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
                loading: () => const Column(
                  children: [
                    TeacherSkeletonBox(height: 82),
                    SizedBox(height: 10),
                    TeacherSkeletonBox(height: 82),
                  ],
                ),
                error: (error, _) => TeacherErrorState(
                  message: teacherFriendlyError(
                    error,
                    'Could not load recent sessions.',
                  ),
                  onRetry: () =>
                      ref.invalidate(teacherAttendanceHistoryProvider),
                ),
              ),
            ],
          ),
        ),
      ),
      endDrawer: const TeacherNavigationDrawer(),
      bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 2),
    );
  }
}

class _RecentSessionTile extends StatelessWidget {
  const _RecentSessionTile({required this.session, required this.palette});

  final Map<String, dynamic> session;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final id = teacherString(session['id']);
    final status = teacherString(session['status'], 'COMPLETED').toUpperCase();
    final cs = teacherMap(session['classSubject']);
    final subject = teacherMap(cs['subject']);
    final schoolClass = teacherMap(cs['schoolClass']);
    final subjectName = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final className = teacherDisplayName(
      teacherString(schoolClass['name'], 'Class'),
    );
    final division = teacherString(schoolClass['division']);
    final classLabel = division.isNotEmpty
        ? '$className ($division)'
        : className;
    final count = teacherInt(teacherMap(session['_count'])['records']);
    final startsAt = session['startsAt'];

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: id.isEmpty
          ? null
          : () => context.push(
              status == 'ACTIVE'
                  ? '/teacher/attendance/active/$id'
                  : '/teacher/attendance/sessions/$id',
            ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: status == 'ACTIVE' ? palette.greenTint : palette.tealTint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              status == 'ACTIVE'
                  ? Icons.sensors_rounded
                  : Icons.fact_check_outlined,
              size: 20,
              color: status == 'ACTIVE'
                  ? palette.success
                  : palette.primaryAction,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subjectName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TeacherTypography.cardHeading.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$classLabel · ${teacherDate(startsAt)} · ${teacherTime(startsAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TeacherStatusBadge.session(context, status, compact: true),
              const SizedBox(height: 4),
              Text(
                '$count marked',
                style: TeacherTypography.supporting.copyWith(
                  fontSize: 11,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
