import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_live_session_provider.dart';
import '../../providers/teacher_providers.dart';

class AttendanceSessionDetailsScreen extends ConsumerStatefulWidget {
  const AttendanceSessionDetailsScreen({super.key});

  @override
  ConsumerState<AttendanceSessionDetailsScreen> createState() =>
      _AttendanceSessionDetailsScreenState();
}

class _AttendanceSessionDetailsScreenState
    extends ConsumerState<AttendanceSessionDetailsScreen> {
  String _searchQuery = '';
  String? _statusFilter;
  final Map<String, String> _pending = {};
  bool _saving = false;
  bool _ending = false;

  Future<bool> _saveAttendance(String sessionId) async {
    if (_pending.isEmpty) return true;
    final roster =
        ref.read(teacherSessionRosterProvider(sessionId)).valueOrNull?['roster']
            as List? ??
        [];
    final existing = <String, String>{};
    for (final item in roster) {
      if (item is! Map) continue;
      final student = item['student'] as Map?;
      final attendance = item['attendance'] as Map?;
      if (student?['id'] != null && attendance?['id'] != null) {
        existing[student!['id'].toString()] = attendance!['id'].toString();
      }
    }
    final additions = <Map<String, dynamic>>[];
    final updates = <Map<String, dynamic>>[];
    for (final entry in _pending.entries) {
      final recordId = existing[entry.key];
      if (recordId == null) {
        additions.add({'studentId': entry.key, 'status': entry.value});
      } else {
        updates.add({'recordId': recordId, 'status': entry.value});
      }
    }
    setState(() => _saving = true);
    try {
      final repository = ref.read(teacherRepositoryProvider);
      if (updates.isNotEmpty) {
        await repository.bulkUpdateAttendance(
          sessionId: sessionId,
          records: updates,
        );
        for (final entry in existing.entries) {
          if (updates.any((record) => record['recordId'] == entry.value)) {
            _pending.remove(entry.key);
          }
        }
      }
      if (additions.isNotEmpty) {
        await repository.bulkMarkAttendance(
          sessionId: sessionId,
          records: additions,
        );
        for (final record in additions) {
          _pending.remove(record['studentId']);
        }
      }
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: 'Attendance changes saved',
          isSuccess: true,
        );
      }
      return true;
    } catch (error) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(error, 'Failed to save attendance.'),
          isError: true,
        );
      }
      return false;
    } finally {
      ref.invalidate(teacherSessionRosterProvider(sessionId));
      ref.invalidate(teacherAttendanceHistoryProvider);
      ref.invalidate(teacherDashboardProvider);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmSave(String sessionId) async {
    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'Save Attendance Updates?',
      message:
          'Save ${_pending.length} pending attendance ${_pending.length == 1 ? 'change' : 'changes'} for this session?',
      confirmLabel: 'Save changes',
      icon: Icons.save_outlined,
    );
    if (confirmed && mounted) {
      await _saveAttendance(sessionId);
    }
  }

  Future<void> _endSession(String sessionId) async {
    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'End session?',
      message: _pending.isEmpty
          ? 'End this attendance session now?'
          : 'Save your ${_pending.length} pending changes before ending this session?',
      confirmLabel: _pending.isEmpty ? 'End session' : 'Save and end',
      destructive: true,
      icon: Icons.stop_circle_outlined,
    );
    if (!confirmed || !mounted) return;
    if (!await _saveAttendance(sessionId) || !mounted) return;
    setState(() => _ending = true);
    try {
      await ref.read(teacherRepositoryProvider).endAttendanceSession(sessionId);
      final liveState = ref.read(teacherLiveBleSessionProvider);
      if (liveState.sessionId == sessionId) {
        await ref
            .read(teacherLiveBleSessionProvider.notifier)
            .stopAndClearAfterSessionEnded();
      }
      ref.invalidate(teacherSessionRosterProvider(sessionId));
      ref.invalidate(teacherAttendanceHistoryProvider);
      ref.invalidate(teacherActiveBackendSessionProvider);
      ref.invalidate(teacherDashboardProvider);
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: 'Session ended successfully',
          isSuccess: true,
        );
      }
    } catch (error) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(error, 'Could not end session.'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _ending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final sessionId =
        GoRouterState.of(context).pathParameters['sessionId'] ?? '';
    final rosterAsync = ref.watch(teacherSessionRosterProvider(sessionId));

    return TeacherSubpageScaffold(
      title: 'Session Details',
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () =>
              ref.invalidate(teacherSessionRosterProvider(sessionId)),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      body: RefreshIndicator(
        color: palette.primaryAction,
        onRefresh: () async {
          ref.invalidate(teacherSessionRosterProvider(sessionId));
        },
        child: rosterAsync.when(
          data: (data) {
            final session = teacherMap(data['session']);
            final summary = teacherMap(data['summary']);
            final roster = data['roster'] as List<dynamic>? ?? const [];

            final classSubject = teacherMap(session['classSubject']);
            final subject = teacherMap(classSubject['subject']);
            final schoolClass = teacherMap(classSubject['schoolClass']);

            final subjectName = teacherDisplayName(
              teacherString(subject['name'], 'Subject'),
            );
            final className = teacherDisplayName(
              teacherString(schoolClass['name'], 'Class'),
            );
            final division = teacherString(schoolClass['division']);
            final fullClassName =
                division.isNotEmpty ? '$className ($division)' : className;
            final sessionCode = teacherString(session['sessionCode']);
            final status = teacherString(
              session['status'],
              'COMPLETED',
            ).toUpperCase();

            final filteredRoster = roster.where((item) {
              if (item is! Map) return false;
              final student = item['student'] as Map?;
              final attendance = item['attendance'] as Map?;
              final name =
                  (student?['fullName']?.toString() ?? '').toLowerCase();
              final studentNo =
                  (student?['studentNumber']?.toString() ?? '').toLowerCase();
              final currentStatus =
                  (_pending[student?['id']?.toString()] ??
                          attendance?['status']?.toString() ??
                          'UNMARKED')
                      .toUpperCase();
              final matchesSearch =
                  _searchQuery.isEmpty ||
                  name.contains(_searchQuery.toLowerCase()) ||
                  studentNo.contains(_searchQuery.toLowerCase());
              final matchesFilter =
                  _statusFilter == null || currentStatus == _statusFilter;
              return matchesSearch && matchesFilter;
            }).toList();

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isCompactPhone(context) ? 14 : 16,
                10,
                isCompactPhone(context) ? 14 : 16,
                28,
              ),
              children: [
                TeacherSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  subjectName,
                                  style: TeacherTypography.sectionHeading
                                      .copyWith(color: palette.textPrimary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  fullClassName,
                                  style: TeacherTypography.supporting.copyWith(
                                    color: palette.primaryAction,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          TeacherStatusBadge.session(context, status),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Started ${teacherDate(session['startsAt'])} · ${teacherTime(session['startsAt'])}',
                        style: TeacherTypography.supporting.copyWith(
                          fontSize: 12,
                          color: palette.textSecondary,
                        ),
                      ),
                      if (session['endedAt'] != null)
                        Text(
                          'Ended ${teacherDate(session['endedAt'])} · ${teacherTime(session['endedAt'])}',
                          style: TeacherTypography.supporting.copyWith(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      if (sessionCode.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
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
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: palette.tealTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.qr_code_rounded,
                                  size: 16,
                                  color: palette.primaryAction,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Code: $sessionCode',
                                    style: TeacherTypography.supporting
                                        .copyWith(
                                          color: palette.primaryAction,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.copy_rounded,
                                  size: 14,
                                  color: palette.primaryAction,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const Divider(height: 22),
                      ResponsiveTiles(
                        minWidth: 56,
                        children: [
                          _SessionStat(
                            'Total',
                            teacherInt(
                              summary['totalStudents'] ?? roster.length,
                            ),
                            palette.textPrimary,
                          ),
                          _SessionStat(
                            'Present',
                            teacherInt(summary['present']),
                            palette.success,
                          ),
                          _SessionStat(
                            'Late',
                            teacherInt(summary['late']),
                            palette.warning,
                          ),
                          _SessionStat(
                            'Absent',
                            teacherInt(summary['absent']),
                            palette.error,
                          ),
                          _SessionStat(
                            'Excused',
                            teacherInt(summary['excused']),
                            palette.info,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (status == 'ACTIVE') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => context.push(
                            '/teacher/attendance/active/$sessionId',
                          ),
                          icon: const Icon(
                            Icons.bluetooth_searching_rounded,
                            size: 18,
                          ),
                          label: const Text('Live BLE control'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _ending || _saving
                            ? null
                            : () => _endSession(sessionId),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: palette.redTint,
                          foregroundColor: palette.error,
                          side: BorderSide(
                            color: palette.error.withValues(alpha: 0.4),
                          ),
                        ),
                        icon: const Icon(Icons.stop_circle_outlined, size: 18),
                        label: Text(_ending ? 'Ending…' : 'End'),
                      ),
                    ],
                  ),
                ],
                if (_pending.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _saving || _ending
                        ? null
                        : () => _confirmSave(sessionId),
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(
                      _saving
                          ? 'Saving changes…'
                          : 'Save ${_pending.length} pending ${_pending.length == 1 ? 'change' : 'changes'}',
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TeacherSearchField(
                  hintText: 'Search student name or seat number…',
                  value: _searchQuery,
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in const [
                        (null, 'All'),
                        ('PRESENT', 'Present'),
                        ('LATE', 'Late'),
                        ('ABSENT', 'Absent'),
                        ('EXCUSED', 'Excused'),
                        ('UNMARKED', 'Unmarked'),
                      ]) ...[
                        TeacherFilterChip(
                          label: entry.$2,
                          selected: _statusFilter == entry.$1,
                          onTap: () =>
                              setState(() => _statusFilter = entry.$1),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (filteredRoster.isEmpty)
                  const TeacherEmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No matching records',
                    message:
                        'No students match the current search or status filter.',
                  )
                else
                  for (final item in filteredRoster) ...[
                    _SessionRecordCard(
                      item: item as Map,
                      pendingStatus: _pending[item['student']?['id']?.toString()],
                      disabled: _saving || _ending,
                      palette: palette,
                      onQuickToggle: (studentId, savedStatus, targetStatus) {
                        setState(() {
                          if (targetStatus == savedStatus) {
                            _pending.remove(studentId);
                          } else {
                            _pending[studentId] = targetStatus;
                          }
                        });
                      },
                      onEdit: (
                        studentId,
                        studentName,
                        recordId,
                        currentStatus,
                        currentNotes,
                      ) => _openEditRecordSheet(
                        context,
                        sessionId: sessionId,
                        studentId: studentId,
                        studentName: studentName,
                        recordId: recordId,
                        currentStatus: currentStatus,
                        currentNotes: currentNotes,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            );
          },
          loading: () => const TeacherListSkeleton(itemCount: 4),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: pageInsets(context),
            children: [
              TeacherErrorState(
                message: teacherFriendlyError(
                  error,
                  'Could not load session details.',
                ),
                onRetry: () =>
                    ref.invalidate(teacherSessionRosterProvider(sessionId)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEditRecordSheet(
    BuildContext context, {
    required String sessionId,
    required String studentId,
    required String studentName,
    required String? recordId,
    required String currentStatus,
    required String? currentNotes,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditRecordBottomSheet(
        sessionId: sessionId,
        studentId: studentId,
        studentName: studentName,
        recordId: recordId,
        initialStatus: currentStatus == 'UNMARKED' ? 'PRESENT' : currentStatus,
        initialNotes: currentNotes,
      ),
    );
  }
}

class _SessionStat extends StatelessWidget {
  const _SessionStat(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$count',
          style: TeacherTypography.sectionHeading.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TeacherTypography.supporting.copyWith(
            fontSize: 11,
            color: TeacherPalette.of(context).textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SessionRecordCard extends StatelessWidget {
  const _SessionRecordCard({
    required this.item,
    required this.pendingStatus,
    required this.disabled,
    required this.palette,
    required this.onQuickToggle,
    required this.onEdit,
  });

  final Map item;
  final String? pendingStatus;
  final bool disabled;
  final TeacherPalette palette;
  final void Function(String studentId, String savedStatus, String target)
      onQuickToggle;
  final void Function(
    String studentId,
    String studentName,
    String? recordId,
    String currentStatus,
    String? currentNotes,
  ) onEdit;

  @override
  Widget build(BuildContext context) {
    final student = item['student'] as Map?;
    final attendance = item['attendance'] as Map?;
    final studentId = teacherString(student?['id']);
    final fullName = teacherDisplayName(
      teacherString(student?['fullName'], 'Student'),
    );
    final studentNo = teacherString(student?['studentNumber'], 'N/A');
    final recordId = attendance?['id']?.toString();
    final savedStatus = teacherString(
      attendance?['status'],
      'UNMARKED',
    ).toUpperCase();
    final currentStatus = (pendingStatus ?? savedStatus).toUpperCase();
    final method = teacherString(attendance?['method']).toUpperCase();
    final notes = teacherString(attendance?['notes']);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      borderColor: pendingStatus != null
          ? palette.warning.withValues(alpha: 0.65)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TeacherAvatar(name: fullName, radius: 19),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TeacherTypography.cardHeading.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      'ID: $studentNo',
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit status & notes',
                onPressed: disabled || studentId.isEmpty || pendingStatus != null
                    ? null
                    : () => onEdit(
                        studentId,
                        fullName,
                        recordId,
                        currentStatus,
                        notes.isEmpty ? null : notes,
                      ),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TeacherStatusBadge.attendance(
                context,
                currentStatus,
                compact: true,
              ),
              if (method.isNotEmpty && currentStatus != 'UNMARKED')
                TeacherStatusBadge(
                  label: method == 'BLE' ? 'Bluetooth' : 'Manual',
                  foreground: palette.textSecondary,
                  background: palette.neutralTint,
                  compact: true,
                ),
              if (pendingStatus != null)
                TeacherStatusBadge(
                  label: 'Unsaved',
                  foreground: palette.warning,
                  background: palette.amberTint,
                  compact: true,
                ),
              ChoiceChip(
                label: const Text('P'),
                tooltip: 'Mark Present',
                selected: currentStatus == 'PRESENT',
                onSelected: disabled || studentId.isEmpty
                    ? null
                    : (_) => onQuickToggle(studentId, savedStatus, 'PRESENT'),
              ),
              ChoiceChip(
                label: const Text('A'),
                tooltip: 'Mark Absent',
                selected: currentStatus == 'ABSENT',
                onSelected: disabled || studentId.isEmpty
                    ? null
                    : (_) => onQuickToggle(studentId, savedStatus, 'ABSENT'),
              ),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Note: $notes',
              style: TeacherTypography.supporting.copyWith(
                fontSize: 12,
                color: palette.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EditRecordBottomSheet extends ConsumerStatefulWidget {
  const _EditRecordBottomSheet({
    required this.sessionId,
    required this.studentId,
    required this.studentName,
    required this.recordId,
    required this.initialStatus,
    this.initialNotes,
  });

  final String sessionId;
  final String studentId;
  final String studentName;
  final String? recordId;
  final String initialStatus;
  final String? initialNotes;

  @override
  ConsumerState<_EditRecordBottomSheet> createState() =>
      __EditRecordBottomSheetState();
}

class __EditRecordBottomSheetState
    extends ConsumerState<_EditRecordBottomSheet> {
  late String _status;
  late final TextEditingController _notesController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _notesController = TextEditingController(text: widget.initialNotes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isLoading = true);
    try {
      final repository = ref.read(teacherRepositoryProvider);
      final trimmedNotes = _notesController.text.trim();
      if (widget.recordId != null && widget.recordId!.isNotEmpty) {
        await repository.correctAttendanceRecord(
          sessionId: widget.sessionId,
          recordId: widget.recordId!,
          status: _status,
          notes: trimmedNotes.isNotEmpty ? trimmedNotes : null,
        );
      } else {
        await repository.manuallyMarkAttendance(
          sessionId: widget.sessionId,
          studentId: widget.studentId,
          status: _status,
          notes: trimmedNotes.isNotEmpty ? trimmedNotes : null,
        );
      }

      ref.invalidate(teacherSessionRosterProvider(widget.sessionId));
      ref.invalidate(teacherAttendanceHistoryProvider);
      ref.invalidate(teacherDashboardProvider);

      if (mounted) {
        Navigator.of(context).pop();
        showTeacherSnackBar(
          context,
          message: 'Attendance updated',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(e, 'Could not update attendance.'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Update Attendance',
              style: TeacherTypography.sectionHeading.copyWith(
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.studentName,
              style: TeacherTypography.supporting.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['PRESENT', 'LATE', 'ABSENT', 'EXCUSED'].map((s) {
                return TeacherFilterChip(
                  label: teacherDisplayName(s),
                  selected: _status == s,
                  onTap: () => setState(() => _status = s),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Optional note',
                hintText: 'e.g. Approved medical leave',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isLoading ? null : _save,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Save changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
