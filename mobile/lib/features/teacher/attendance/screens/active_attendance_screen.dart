import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/ble/ble_attendance_channel.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_live_session_provider.dart';
import '../../providers/teacher_providers.dart';

class ActiveAttendanceScreen extends ConsumerStatefulWidget {
  const ActiveAttendanceScreen({super.key, this.fromHistory = false});

  final bool fromHistory;

  @override
  ConsumerState<ActiveAttendanceScreen> createState() =>
      _ActiveAttendanceScreenState();
}

class _ActiveAttendanceScreenState
    extends ConsumerState<ActiveAttendanceScreen> {
  String _searchQuery = '';
  String? _statusFilter;
  bool _isSaving = false;
  bool _isEnding = false;
  bool _loggedRosterError = false;
  Object? _lastSyncedRosterData;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final sessionId =
        GoRouterState.of(context).pathParameters['sessionId'] ?? '';
    final extra = GoRouterState.of(context).extra;
    final enableBle =
        !widget.fromHistory && !(extra is Map && extra['enableBle'] == false);

    final rosterAsync = ref.watch(teacherSessionRosterProvider(sessionId));
    final liveState = ref.watch(teacherLiveBleSessionProvider);
    final liveNotifier = ref.read(teacherLiveBleSessionProvider.notifier);

    final rosterSessionStatus = rosterAsync.asData?.value['session']?['status']
        ?.toString();

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        title: const Text('Attendance'),
        actions: [
          if (rosterSessionStatus == 'ACTIVE')
            TextButton.icon(
              onPressed: (_isSaving || _isEnding)
                  ? null
                  : () => _confirmEndSession(sessionId),
              icon: const Icon(Icons.stop_circle_outlined, size: 18),
              label: const Text('End'),
              style: TextButton.styleFrom(foregroundColor: palette.error),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Roster',
            onPressed: () {
              _lastSyncedRosterData = null;
              liveNotifier.markRosterRefreshNeeded();
              ref.invalidate(teacherSessionRosterProvider(sessionId));
            },
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: RefreshIndicator(
          color: palette.primaryAction,
          onRefresh: () async {
            _lastSyncedRosterData = null;
            liveNotifier.markRosterRefreshNeeded();
            ref.invalidate(teacherSessionRosterProvider(sessionId));
          },
          child: rosterAsync.when(
            data: (data) {
              _loggedRosterError = false;
              final session = teacherMap(data['session']);
              final roster = data['roster'] as List<dynamic>? ?? const [];

              if (!identical(_lastSyncedRosterData, data) ||
                  liveState.loadedSessionId != sessionId) {
                _lastSyncedRosterData = data;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  unawaited(
                    liveNotifier.syncRoster(
                      sessionId: sessionId,
                      session: session,
                      roster: roster,
                      enableBle: enableBle,
                    ),
                  );
                });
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
              final sessionStatus =
                  session['status']?.toString().toUpperCase() ?? 'ACTIVE';
              final sessionCode = session['sessionCode']?.toString() ?? '';
              final expiresAt = DateTime.tryParse(
                session['expiresAt']?.toString() ?? '',
              )?.toLocal();

              // Build effective selections: live notifier state merged with initial roster.
              final effectiveSelections = <String, String>{};
              for (final item in roster) {
                if (item is! Map) continue;
                final student = item['student'] as Map?;
                final attendance = item['attendance'] as Map?;
                final studentId = student?['id']?.toString();
                if (studentId == null) continue;
                final fromLive = liveState.sessionId == sessionId
                    ? liveState.localSelections[studentId]
                    : null;
                if (fromLive != null) {
                  effectiveSelections[studentId] = fromLive;
                } else {
                  final raw = attendance?['status']?.toString().toUpperCase();
                  if (raw != null && raw.isNotEmpty && raw != 'UNMARKED') {
                    effectiveSelections[studentId] = raw;
                  }
                }
              }

              final totalStudents = roster.length;
              var presentCount = 0;
              var lateCount = 0;
              var excusedCount = 0;
              var absentCount = 0;
              var unmarkedCount = 0;

              for (final item in roster) {
                if (item is! Map) continue;
                final studentId = item['student']?['id']?.toString();
                final sel = studentId == null
                    ? null
                    : effectiveSelections[studentId];
                switch (sel) {
                  case 'PRESENT':
                    presentCount++;
                    break;
                  case 'LATE':
                    lateCount++;
                    break;
                  case 'EXCUSED':
                    excusedCount++;
                    break;
                  case 'ABSENT':
                    absentCount++;
                    break;
                  default:
                    unmarkedCount++;
                }
              }

              final filteredRoster = roster.where((item) {
                if (item is! Map) return false;
                final student = item['student'] as Map?;
                final studentId = student?['id']?.toString() ?? '';
                final name = (student?['fullName']?.toString() ?? '')
                    .toLowerCase();
                final studentNo = (student?['studentNumber']?.toString() ?? '')
                    .toLowerCase();
                final currentStatus =
                    effectiveSelections[studentId] ?? 'UNMARKED';

                final matchesSearch =
                    _searchQuery.isEmpty ||
                    name.contains(_searchQuery.toLowerCase()) ||
                    studentNo.contains(_searchQuery.toLowerCase());
                final matchesFilter =
                    _statusFilter == null || currentStatus == _statusFilter;
                return matchesSearch && matchesFilter;
              }).toList();

              final unsavedCount = liveState.sessionId == sessionId
                  ? liveState.unsavedPendingCount
                  : 0;

              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        isCompactPhone(context) ? 14 : 16,
                        10,
                        isCompactPhone(context) ? 14 : 16,
                        20,
                      ),
                      children: [
                        // 1. Session Header Card + Session Code + Countdown Timer
                        TeacherSurfaceCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$fullClassName • $subjectName',
                                      style: TeacherTypography.sectionHeading
                                          .copyWith(
                                            fontSize: 17,
                                            color: palette.textPrimary,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TeacherStatusBadge.session(
                                    context,
                                    sessionStatus,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Material(
                                color: palette.tealTint,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: sessionCode.isEmpty
                                      ? null
                                      : () async {
                                          await Clipboard.setData(
                                            ClipboardData(text: sessionCode),
                                          );
                                          if (context.mounted) {
                                            showTeacherSnackBar(
                                              context,
                                              message: 'Session code copied',
                                              isSuccess: true,
                                            );
                                          }
                                        },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: palette.brandAccent.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'SESSION CODE',
                                                style: TeacherTypography
                                                    .supporting
                                                    .copyWith(
                                                      fontSize: 10.5,
                                                      letterSpacing: 0.8,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          palette.primaryAction,
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                sessionCode.isEmpty
                                                    ? '—'
                                                    : sessionCode,
                                                style: TeacherTypography
                                                    .cardHeading
                                                    .copyWith(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 0.5,
                                                      color:
                                                          palette.textPrimary,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (sessionCode.isNotEmpty)
                                          IconButton.filledTonal(
                                            tooltip: 'Copy session code',
                                            onPressed: () async {
                                              await Clipboard.setData(
                                                ClipboardData(
                                                  text: sessionCode,
                                                ),
                                              );
                                              if (context.mounted) {
                                                showTeacherSnackBar(
                                                  context,
                                                  message:
                                                      'Session code copied',
                                                  isSuccess: true,
                                                );
                                              }
                                            },
                                            style: IconButton.styleFrom(
                                              backgroundColor: palette.surface,
                                              foregroundColor:
                                                  palette.primaryAction,
                                              minimumSize: const Size(40, 40),
                                            ),
                                            icon: const Icon(
                                              Icons.copy_rounded,
                                              size: 18,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final scale = MediaQuery.textScalerOf(
                                    context,
                                  ).scale(1);
                                  final stacked =
                                      constraints.maxWidth / scale < 260;
                                  final times = Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Started ${teacherDate(session['startsAt'])} · ${teacherTime(session['startsAt'])}',
                                        style: TeacherTypography.supporting
                                            .copyWith(
                                              fontSize: 12,
                                              color: palette.textSecondary,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Ends ${teacherDate(session['expiresAt'])} · ${teacherTime(session['expiresAt'])}',
                                        style: TeacherTypography.supporting
                                            .copyWith(
                                              fontSize: 12,
                                              color: palette.textSecondary,
                                            ),
                                      ),
                                    ],
                                  );
                                  final countdown =
                                      (sessionStatus == 'ACTIVE' &&
                                          expiresAt != null)
                                      ? _LiveCountdownBadge(
                                          expiresAt: expiresAt,
                                          palette: palette,
                                        )
                                      : null;
                                  if (countdown == null) return times;
                                  if (stacked) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        times,
                                        const SizedBox(height: 10),
                                        countdown,
                                      ],
                                    );
                                  }
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(child: times),
                                      const SizedBox(width: 8),
                                      countdown,
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 3. Live Bluetooth Advertising & Radar Control Card
                        _BleControlCard(
                          liveState: liveState,
                          sessionStatus: sessionStatus,
                          enableBle: enableBle,
                          palette: palette,
                          onRetry: () =>
                              unawaited(liveNotifier.retryAdvertising(session)),
                          onGrantPermission: () async {
                            await BleAttendanceChannel.instance
                                .requestPermissions(role: 'TEACHER');
                            if (mounted) {
                              await liveNotifier.retryAdvertising(session);
                            }
                          },
                          onOpenSettings: () async {
                            try {
                              await BleAttendanceChannel.instance
                                  .openBluetoothSettings();
                            } catch (_) {}
                          },
                        ),
                        const SizedBox(height: 12),

                        // 4. Real-Time Attendance Breakdown Counters
                        TeacherSurfaceCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Roster overview',
                                      style: TeacherTypography.cardHeading
                                          .copyWith(
                                            fontSize: 14.5,
                                            color: palette.textPrimary,
                                          ),
                                    ),
                                  ),
                                  if (unsavedCount > 0)
                                    TeacherStatusBadge(
                                      label: '$unsavedCount unsaved',
                                      foreground: palette.warning,
                                      background: palette.amberTint,
                                      compact: true,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ResponsiveTiles(
                                minWidth: 56,
                                children: [
                                  _CountPill(
                                    label: 'Total',
                                    count: totalStudents,
                                    color: palette.textPrimary,
                                    tint: palette.neutralTint,
                                  ),
                                  _CountPill(
                                    label: 'Present',
                                    count: presentCount,
                                    color: palette.success,
                                    tint: palette.greenTint,
                                  ),
                                  _CountPill(
                                    label: 'Absent',
                                    count: absentCount,
                                    color: palette.error,
                                    tint: palette.redTint,
                                  ),
                                  _CountPill(
                                    label: 'Late',
                                    count: lateCount,
                                    color: palette.warning,
                                    tint: palette.amberTint,
                                  ),
                                  _CountPill(
                                    label: 'Unmarked',
                                    count: unmarkedCount,
                                    color: palette.neutralAccent,
                                    tint: palette.neutralTint,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 5. Bulk Actions
                        ResponsiveTiles(
                          minWidth: 140,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _isSaving || _isEnding
                                  ? null
                                  : () => _confirmMarkAllPresent(roster),
                              icon: Icon(
                                Icons.done_all_rounded,
                                size: 18,
                                color: palette.primaryAction,
                              ),
                              label: const Text('Mark All Present'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _isSaving || _isEnding
                                  ? null
                                  : () => _confirmClearAll(sessionId),
                              icon: Icon(
                                Icons.restart_alt_rounded,
                                size: 18,
                                color: palette.textSecondary,
                              ),
                              label: const Text('Clear Unsaved'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // 6. Search & Status Filters
                        TeacherSearchField(
                          hintText: 'Search student name or seat number…',
                          value: _searchQuery,
                          onChanged: (v) => setState(() => _searchQuery = v),
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              TeacherFilterChip(
                                label: 'All ($totalStudents)',
                                selected: _statusFilter == null,
                                onTap: () =>
                                    setState(() => _statusFilter = null),
                              ),
                              const SizedBox(width: 8),
                              TeacherFilterChip(
                                label: 'Present ($presentCount)',
                                selected: _statusFilter == 'PRESENT',
                                onTap: () =>
                                    setState(() => _statusFilter = 'PRESENT'),
                              ),
                              const SizedBox(width: 8),
                              TeacherFilterChip(
                                label: 'Absent ($absentCount)',
                                selected: _statusFilter == 'ABSENT',
                                onTap: () =>
                                    setState(() => _statusFilter = 'ABSENT'),
                              ),
                              const SizedBox(width: 8),
                              TeacherFilterChip(
                                label: 'Late ($lateCount)',
                                selected: _statusFilter == 'LATE',
                                onTap: () =>
                                    setState(() => _statusFilter = 'LATE'),
                              ),
                              const SizedBox(width: 8),
                              TeacherFilterChip(
                                label: 'Excused ($excusedCount)',
                                selected: _statusFilter == 'EXCUSED',
                                onTap: () =>
                                    setState(() => _statusFilter = 'EXCUSED'),
                              ),
                              const SizedBox(width: 8),
                              TeacherFilterChip(
                                label: 'Unmarked ($unmarkedCount)',
                                selected: _statusFilter == 'UNMARKED',
                                onTap: () =>
                                    setState(() => _statusFilter = 'UNMARKED'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 7. Student Roster Cards
                        if (filteredRoster.isEmpty)
                          const TeacherEmptyState(
                            icon: Icons.people_outline_rounded,
                            title: 'No matching students',
                            message:
                                'Adjust your search or status filter, or check student enrollments for this class.',
                          )
                        else
                          for (final item in filteredRoster)
                            _buildStudentRow(
                              context: context,
                              item: item as Map,
                              effectiveSelections: effectiveSelections,
                              liveState: liveState,
                              liveNotifier: liveNotifier,
                              palette: palette,
                            ),
                      ],
                    ),
                  ),

                  // 8. Sticky Action Footer
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      border: Border(top: BorderSide(color: palette.divider)),
                      boxShadow: palette.cardShadow,
                    ),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        children: [
                          if (sessionStatus == 'ACTIVE') ...[
                            Expanded(
                              child: OutlinedButton(
                                onPressed: (_isSaving || _isEnding)
                                    ? null
                                    : () => _confirmEndSession(sessionId),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: palette.redTint,
                                  foregroundColor: palette.error,
                                  side: BorderSide(
                                    color: palette.error.withValues(alpha: 0.4),
                                  ),
                                  minimumSize: const Size(double.infinity, 50),
                                ),
                                child: _isEnding
                                    ? SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: palette.error,
                                        ),
                                      )
                                    : const Text(
                                        'End Session',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ] else
                            Expanded(
                              child: Text(
                                'Session ${teacherDisplayName(sessionStatus)}',
                                style: TeacherTypography.supporting.copyWith(
                                  color: palette.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          Expanded(
                            child: FilledButton(
                              onPressed: (_isSaving || _isEnding)
                                  ? null
                                  : () => _saveAttendance(sessionId),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(double.infinity, 50),
                              ),
                              child: _isSaving
                                  ? const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Saving…',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    )
                                  : const Text(
                                      'Save Attendance',
                                      textAlign: TextAlign.center,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
            loading: () => const TeacherListSkeleton(itemCount: 5),
            error: (error, _) {
              if (!_loggedRosterError) {
                _loggedRosterError = true;
                BleAttendanceChannel.log(
                  'TEACHER',
                  'BLE startup blocked: active session roster failed to load; '
                      'error=$error',
                );
              }
              return Padding(
                padding: pageInsets(context),
                child: Center(
                  child: TeacherErrorState(
                    message: teacherFriendlyError(
                      error,
                      'Unable to load the session roster.',
                    ),
                    onRetry: () =>
                        ref.invalidate(teacherSessionRosterProvider(sessionId)),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStudentRow({
    required BuildContext context,
    required Map item,
    required Map<String, String> effectiveSelections,
    required TeacherLiveBleSessionState liveState,
    required TeacherLiveBleSessionNotifier liveNotifier,
    required TeacherPalette palette,
  }) {
    final student = item['student'] as Map?;
    final studentId = student?['id']?.toString() ?? '';
    final fullName = teacherDisplayName(
      teacherString(student?['fullName'], 'Student'),
    );
    final studentNo = teacherString(student?['studentNumber'], 'N/A');

    final currentStatus = effectiveSelections[studentId] ?? 'UNMARKED';
    final isBleMarked = liveState.bleSelections.containsKey(studentId);
    final bleTime = liveState.bleReceivedAt[studentId];
    final isUnsaved =
        isBleMarked ||
        (effectiveSelections[studentId] != null &&
            effectiveSelections[studentId] !=
                liveState.savedStatuses[studentId]);

    final borderColor = switch (currentStatus) {
      'PRESENT' => palette.success.withValues(alpha: 0.45),
      'ABSENT' => palette.error.withValues(alpha: 0.45),
      'LATE' => palette.warning.withValues(alpha: 0.45),
      'EXCUSED' => palette.info.withValues(alpha: 0.45),
      _ => palette.border,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TeacherSurfaceCard(
        padding: const EdgeInsets.all(14),
        borderColor: borderColor,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final compactRow = constraints.maxWidth / scale < 235;
            final badges = Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TeacherStatusBadge.attendance(
                  context,
                  currentStatus,
                  compact: true,
                ),
                if (isBleMarked)
                  TeacherStatusBadge(
                    label: bleTime != null
                        ? 'BLE · ${teacherTime(bleTime)}'
                        : 'BLE',
                    foreground: palette.primaryAction,
                    background: palette.tealTint,
                    icon: Icons.bluetooth_connected_rounded,
                    compact: true,
                  ),
                if (isUnsaved)
                  TeacherStatusBadge(
                    label: 'Unsaved',
                    foreground: palette.warning,
                    background: palette.amberTint,
                    compact: true,
                  ),
              ],
            );
            final controls = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AttendanceToggle(
                  status: currentStatus,
                  onPressed: _isSaving || _isEnding
                      ? null
                      : () {
                          final next = currentStatus == 'PRESENT'
                              ? 'ABSENT'
                              : 'PRESENT';
                          liveNotifier.setManualSelection(studentId, next);
                        },
                ),
                IconButton(
                  tooltip: 'More attendance statuses',
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 40,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: palette.textSecondary,
                  ),
                  onPressed: _isSaving || _isEnding
                      ? null
                      : () => _pickStatusSheet(
                          context,
                          fullName,
                          studentId,
                          liveNotifier,
                        ),
                ),
              ],
            );

            if (compactRow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      TeacherAvatar(name: fullName, radius: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fullName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TeacherTypography.cardHeading.copyWith(
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Seat: $studentNo',
                              style: TeacherTypography.supporting.copyWith(
                                fontSize: 12,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      controls,
                    ],
                  ),
                  const SizedBox(height: 8),
                  badges,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                TeacherAvatar(name: fullName, radius: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TeacherTypography.cardHeading.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Seat: $studentNo',
                        style: TeacherTypography.supporting.copyWith(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      badges,
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                controls,
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _pickStatusSheet(
    BuildContext context,
    String studentName,
    String studentId,
    TeacherLiveBleSessionNotifier liveNotifier,
  ) async {
    final palette = TeacherPalette.of(context);
    final status = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                studentName,
                style: TeacherTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.check_circle_rounded,
                  color: palette.success,
                ),
                title: const Text('Present'),
                onTap: () => Navigator.pop(ctx, 'PRESENT'),
              ),
              ListTile(
                leading: Icon(Icons.schedule_rounded, color: palette.warning),
                title: const Text('Late'),
                onTap: () => Navigator.pop(ctx, 'LATE'),
              ),
              ListTile(
                leading: Icon(Icons.verified_outlined, color: palette.info),
                title: const Text('Excused'),
                onTap: () => Navigator.pop(ctx, 'EXCUSED'),
              ),
              ListTile(
                leading: Icon(Icons.cancel_rounded, color: palette.error),
                title: const Text('Absent'),
                onTap: () => Navigator.pop(ctx, 'ABSENT'),
              ),
            ],
          ),
        ),
      ),
    );
    if (status != null && mounted) {
      liveNotifier.setManualSelection(studentId, status);
    }
  }

  Future<void> _confirmMarkAllPresent(List<dynamic> roster) async {
    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'Mark All Present',
      message:
          'Mark all ${roster.length} students in this roster as Present? You can adjust individual students before saving.',
      confirmLabel: 'Mark All Present',
      icon: Icons.done_all_rounded,
    );
    if (confirmed && mounted) {
      ref.read(teacherLiveBleSessionProvider.notifier).markAllPresent(roster);
    }
  }

  Future<void> _confirmClearAll(String sessionId) async {
    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'Clear Unsaved Selections',
      message:
          'Discard unsaved local and Bluetooth selections and restore the last saved roster from the server?',
      confirmLabel: 'Clear Unsaved',
      destructive: true,
      icon: Icons.restart_alt_rounded,
    );
    if (confirmed && mounted) {
      _lastSyncedRosterData = null;
      await ref
          .read(teacherLiveBleSessionProvider.notifier)
          .clearUnsavedSelections();
      if (!mounted) return;
      ref.invalidate(teacherSessionRosterProvider(sessionId));
    }
  }

  Future<bool> _saveAttendance(
    String sessionId, {
    bool showSuccess = true,
  }) async {
    final liveState = ref.read(teacherLiveBleSessionProvider);
    final liveNotifier = ref.read(teacherLiveBleSessionProvider.notifier);

    if (liveState.localSelections.isEmpty) {
      return true;
    }

    setState(() => _isSaving = true);

    try {
      final repository = ref.read(teacherRepositoryProvider);
      final bleRecords = <Map<String, dynamic>>[];
      final newRecords = <Map<String, dynamic>>[];
      final updateRecords = <Map<String, dynamic>>[];

      liveState.localSelections.forEach((studentId, status) {
        final deviceId = liveState.bleSelections[studentId];
        if (deviceId != null && status == 'PRESENT') {
          bleRecords.add({'studentId': studentId, 'deviceId': deviceId});
        } else if (status != liveState.savedStatuses[studentId]) {
          final recordId = liveState.existingRecordIds[studentId];
          if (recordId == null) {
            newRecords.add({'studentId': studentId, 'status': status});
          } else {
            updateRecords.add({'recordId': recordId, 'status': status});
          }
        }
      });

      if (bleRecords.isNotEmpty) {
        final result = await repository.recordBleAttendance(
          sessionId: sessionId,
          records: bleRecords,
        );
        liveNotifier.rememberSavedRecords(result);
        await liveNotifier.removeBleQueuedStudents(
          bleRecords.map((r) => r['studentId'].toString()),
        );
      }
      if (newRecords.isNotEmpty) {
        final result = await repository.bulkMarkAttendance(
          sessionId: sessionId,
          records: newRecords,
        );
        liveNotifier.rememberSavedRecords(result);
      }
      if (updateRecords.isNotEmpty) {
        final result = await repository.bulkUpdateAttendance(
          sessionId: sessionId,
          records: updateRecords,
        );
        liveNotifier.rememberSavedRecords(result);
      }

      if (!mounted) return true;
      _lastSyncedRosterData = null;
      liveNotifier.markRosterRefreshNeeded();
      ref.invalidate(teacherSessionRosterProvider(sessionId));
      ref.invalidate(teacherAttendanceHistoryProvider);
      ref.invalidate(teacherDashboardProvider);
      ref.invalidate(teacherDashboardSummaryProvider);

      if (showSuccess) {
        showTeacherSnackBar(
          context,
          message: 'Attendance saved successfully!',
          isSuccess: true,
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(e, 'Could not save attendance.'),
          isError: true,
        );
      }
      return false;
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _confirmEndSession(String sessionId) async {
    final session = ref
        .read(teacherSessionRosterProvider(sessionId))
        .valueOrNull?['session'];
    final automaticAbsences =
        session is Map && session['rosterCaptured'] == true;

    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'End session?',
      message: automaticAbsences
          ? 'Your selections will be saved. Students who are still unmarked will be marked absent automatically.'
          : 'Save attendance and end this session?',
      confirmLabel: 'Save and end',
      destructive: true,
      icon: Icons.stop_circle_outlined,
    );

    if (confirmed && mounted) {
      final saved = await _saveAttendance(sessionId, showSuccess: false);
      if (saved && mounted) {
        await _endSession(sessionId);
      }
    }
  }

  Future<void> _endSession(String sessionId) async {
    setState(() => _isEnding = true);
    final live = ref.read(teacherLiveBleSessionProvider.notifier);
    try {
      if (BleAttendanceChannel.verifiedMode &&
          !await live.prepareVerifiedFinalization(sessionId)) {
        if (!mounted) return;
        showTeacherSnackBar(
          context,
          message:
              'Verified check-ins are still pending. Retry synchronization before ending this session.',
          isError: true,
        );
        return;
      }
      if (!mounted) return;
      final repository = ref.read(teacherRepositoryProvider);
      await repository.endAttendanceSession(sessionId);
      final bleStopError = await ref
          .read(teacherLiveBleSessionProvider.notifier)
          .stopAndClearAfterSessionEnded();

      if (!mounted) return;
      ref.invalidate(teacherSessionRosterProvider(sessionId));
      ref.invalidate(teacherAttendanceHistoryProvider);
      ref.invalidate(teacherActiveBackendSessionProvider);
      ref.invalidate(teacherDashboardProvider);
      ref.invalidate(teacherDashboardSummaryProvider);

      showTeacherSnackBar(
        context,
        message: bleStopError == null
            ? 'Session ended successfully'
            : 'Session ended, but Bluetooth stop failed: $bleStopError',
        isError: bleStopError != null,
        isSuccess: bleStopError == null,
      );

      if (ModalRoute.of(context)?.isCurrent == true) {
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.pop();
        } else {
          context.go(
            widget.fromHistory
                ? '/teacher/attendance/history'
                : '/teacher/attendance',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(e, 'Could not end the session.'),
          isError: true,
        );
      }
    } finally {
      live.releaseVerifiedFinalization();
      if (mounted) {
        setState(() => _isEnding = false);
      }
    }
  }
}

class _LiveCountdownBadge extends StatefulWidget {
  const _LiveCountdownBadge({required this.expiresAt, required this.palette});

  final DateTime expiresAt;
  final TeacherPalette palette;

  @override
  State<_LiveCountdownBadge> createState() => _LiveCountdownBadgeState();
}

class _LiveCountdownBadgeState extends State<_LiveCountdownBadge> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.expiresAt.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _remaining = widget.expiresAt.difference(DateTime.now());
      });
    });
  }

  @override
  void didUpdateWidget(covariant _LiveCountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiresAt != widget.expiresAt) {
      _remaining = widget.expiresAt.difference(DateTime.now());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expired = _remaining.isNegative || _remaining.inSeconds == 0;
    final urgent = !expired && _remaining.inMinutes < 2;
    final accent = expired || urgent
        ? widget.palette.error
        : widget.palette.primaryAction;
    final bg = expired || urgent
        ? widget.palette.redTint
        : widget.palette.tealTint;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            expired ? 'EXPIRED' : 'TIME LEFT',
            style: TeacherTypography.supporting.copyWith(
              fontSize: 10,
              letterSpacing: 0.7,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          Text(
            teacherFormatCountdown(_remaining),
            style: TeacherTypography.liveTimer.copyWith(
              fontSize: 22,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _BleControlCard extends ConsumerStatefulWidget {
  const _BleControlCard({
    required this.liveState,
    required this.sessionStatus,
    required this.enableBle,
    required this.palette,
    required this.onRetry,
    required this.onGrantPermission,
    required this.onOpenSettings,
  });

  final TeacherLiveBleSessionState liveState;
  final String sessionStatus;
  final bool enableBle;
  final TeacherPalette palette;
  final VoidCallback onRetry;
  final VoidCallback onGrantPermission;
  final VoidCallback onOpenSettings;

  @override
  ConsumerState<_BleControlCard> createState() => _BleControlCardState();
}

class _BleControlCardState extends ConsumerState<_BleControlCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _BleControlCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate = widget.liveState.isGenuinelyAdvertising;
    if (shouldAnimate && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2200),
      )..repeat();
    } else if (!shouldAnimate && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final state = widget.liveState;
    final phase = widget.sessionStatus != 'ACTIVE'
        ? (widget.sessionStatus == 'EXPIRED'
              ? BleAdvertisingPhase.expired
              : BleAdvertisingPhase.ended)
        : (!widget.enableBle
              ? BleAdvertisingPhase.teacherControlsOnly
              : state.phase);

    final (title, accent, tint, icon) = switch (phase) {
      BleAdvertisingPhase.advertising => (
        'Bluetooth Live Broadcast',
        palette.primaryAction,
        palette.tealTint,
        Icons.bluetooth_searching_rounded,
      ),
      BleAdvertisingPhase.starting || BleAdvertisingPhase.inactive => (
        'Bluetooth Initializing',
        palette.info,
        palette.blueTint,
        Icons.bluetooth_rounded,
      ),
      BleAdvertisingPhase.permissionDenied => (
        'Bluetooth Permission Needed',
        palette.warning,
        palette.amberTint,
        Icons.bluetooth_disabled_rounded,
      ),
      BleAdvertisingPhase.bluetoothDisabled => (
        'Bluetooth Turned Off',
        palette.warning,
        palette.amberTint,
        Icons.bluetooth_disabled_rounded,
      ),
      BleAdvertisingPhase.failed => (
        'Bluetooth Broadcast Failed',
        palette.error,
        palette.redTint,
        Icons.error_outline_rounded,
      ),
      BleAdvertisingPhase.teacherControlsOnly => (
        'Teacher Controls Only',
        palette.neutralAccent,
        palette.neutralTint,
        Icons.fact_check_outlined,
      ),
      BleAdvertisingPhase.expired || BleAdvertisingPhase.ended => (
        'Bluetooth Stopped',
        palette.neutralAccent,
        palette.neutralTint,
        Icons.sensors_off_rounded,
      ),
    };

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final showAnimatedRadar =
        phase == BleAdvertisingPhase.advertising &&
        state.isGenuinelyAdvertising &&
        !disableAnimations &&
        _controller != null;

    final showRetry =
        widget.sessionStatus == 'ACTIVE' &&
        (phase == BleAdvertisingPhase.failed ||
            phase == BleAdvertisingPhase.bluetoothDisabled ||
            phase == BleAdvertisingPhase.permissionDenied);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      borderColor: accent.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (showAnimatedRadar)
                      AnimatedBuilder(
                        animation: _controller!,
                        builder: (_, _) => CustomPaint(
                          size: const Size(52, 52),
                          painter: _RadarPainter(
                            progress: _controller!.value,
                            color: palette.brandAccent,
                          ),
                        ),
                      ),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: tint,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(icon, size: 20, color: accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TeacherTypography.cardHeading.copyWith(
                        fontSize: 15,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${state.statusMessage}${state.bleMarkedCount > 0 ? ' · ${state.bleMarkedCount} received via BLE' : ''}',
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (BleAttendanceChannel.verifiedMode)
            OutlinedButton.icon(
              onPressed: () => ref
                  .read(teacherLiveBleSessionProvider.notifier)
                  .syncVerifiedAttendance(manual: true),
              icon: const Icon(Icons.sync, size: 16),
              label: const Text('Sync verified check-ins'),
            ),
          if (showRetry) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (phase == BleAdvertisingPhase.permissionDenied)
                  FilledButton.tonal(
                    onPressed: widget.onGrantPermission,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 38),
                    ),
                    child: const Text('Grant permission'),
                  ),
                if (phase == BleAdvertisingPhase.bluetoothDisabled)
                  FilledButton.tonal(
                    onPressed: widget.onOpenSettings,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 38),
                    ),
                    child: const Text('Bluetooth settings'),
                  ),
                OutlinedButton.icon(
                  onPressed: widget.onRetry,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 38),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retry Bluetooth'),
                ),
              ],
            ),
          ],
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
    final maxRadius = math.min(size.width, size.height) / 2;
    for (var i = 0; i < 2; i++) {
      final p = (progress + i * 0.5) % 1.0;
      final radius = 14 + (maxRadius - 14) * p;
      final paint = Paint()
        ..color = color.withValues(alpha: (1 - p) * 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
    required this.tint,
  });

  final String label;
  final int count;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TeacherTypography.sectionHeading.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TeacherTypography.supporting.copyWith(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceToggle extends StatelessWidget {
  const _AttendanceToggle({required this.status, required this.onPressed});

  final String status;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final (label, description, color) = switch (status) {
      'PRESENT' => ('P', 'Present. Tap to mark absent', palette.success),
      'LATE' => ('L', 'Late. Tap to mark present', palette.warning),
      'EXCUSED' => ('E', 'Excused. Tap to mark present', palette.info),
      'ABSENT' => ('A', 'Absent. Tap to mark present', palette.error),
      _ => ('A', 'Unmarked. Tap to mark present', palette.neutralAccent),
    };
    return Semantics(
      toggled: status == 'PRESENT',
      child: Tooltip(
        message: description,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
