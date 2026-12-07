import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class AttendanceHistoryScreen extends ConsumerStatefulWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  ConsumerState<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState
    extends ConsumerState<AttendanceHistoryScreen> {
  String? _selectedClassId;
  String? _selectedStatus;
  bool _appliedQuery = false;
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  List<Map<String, dynamic>> _sessions = const [];
  bool _hasNextPage = false;
  int _totalRecords = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_appliedQuery) {
      _appliedQuery = true;
      final qClass = GoRouterState.of(context).uri.queryParameters['classId'];
      if (qClass != null && qClass.isNotEmpty) {
        _selectedClassId = qClass;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load(reset: true));
      });
    }
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final data = await ref
          .read(teacherRepositoryProvider)
          .getAttendanceHistory(
            page: reset ? 1 : _page + 1,
            limit: 20,
            classId: _selectedClassId,
          );
      if (!mounted) return;
      final fetched = teacherMaps(
        data['sessions'] ?? data['history'] ?? data['data'],
      );
      final pagination = teacherMap(data['pagination']);
      setState(() {
        _sessions = reset ? fetched : [..._sessions, ...fetched];
        _page = reset ? 1 : _page + 1;
        _hasNextPage = pagination['hasNextPage'] == true;
        _totalRecords = teacherInt(pagination['totalRecords']);
        if (_totalRecords == 0) _totalRecords = _sessions.length;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = teacherFriendlyError(e, 'Failed to load attendance history.');
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final classesAsync = ref.watch(teacherAssignedClassesProvider);
    final assignedClasses = teacherMaps(
      classesAsync.asData?.value['classes'] ??
          classesAsync.asData?.value['data'] ??
          classesAsync.asData?.value,
    ).map((item) {
      final inner = item['class'] ?? item['schoolClass'];
      return inner is Map ? Map<String, dynamic>.from(inner) : item;
    }).toList();

    final visibleSessions = _selectedStatus == null
        ? _sessions
        : _sessions
            .where(
              (s) =>
                  teacherString(s['status']).toUpperCase() == _selectedStatus,
            )
            .toList();

    final activeCount = _sessions
        .where((s) => teacherString(s['status']).toUpperCase() == 'ACTIVE')
        .length;
    final completedCount = _sessions
        .where((s) => teacherString(s['status']).toUpperCase() == 'COMPLETED')
        .length;

    return TeacherSubpageScaffold(
      title: 'Attendance History',
      subtitle: _totalRecords > 0 ? '$_totalRecords recorded sessions' : null,
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => _load(reset: true),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      body: RefreshIndicator(
        color: palette.primaryAction,
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isCompactPhone(context) ? 14 : 16,
            10,
            isCompactPhone(context) ? 14 : 16,
            24,
          ),
          children: [
            if (assignedClasses.isNotEmpty) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    TeacherFilterChip(
                      label: 'All classes',
                      selected: _selectedClassId == null,
                      onTap: () {
                        setState(() => _selectedClassId = null);
                        unawaited(_load(reset: true));
                      },
                    ),
                    for (final cls in assignedClasses) ...[
                      const SizedBox(width: 8),
                      TeacherFilterChip(
                        label: _classLabel(cls),
                        selected:
                            teacherString(cls['id']) == _selectedClassId,
                        onTap: () {
                          final id = teacherString(cls['id']);
                          setState(() => _selectedClassId = id);
                          unawaited(_load(reset: true));
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    (null, 'All statuses'),
                    ('ACTIVE', 'Live'),
                    ('COMPLETED', 'Completed'),
                    ('EXPIRED', 'Expired'),
                  ]) ...[
                    TeacherFilterChip(
                      label: entry.$2,
                      selected: _selectedStatus == entry.$1,
                      onTap: () => setState(() => _selectedStatus = entry.$1),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (!_loading && _error == null && _sessions.isNotEmpty) ...[
              ResponsiveTiles(
                minWidth: 92,
                children: [
                  TeacherMetricCard(
                    label: 'Total',
                    value: '$_totalRecords',
                    icon: Icons.history_rounded,
                    accentColor: palette.primaryAction,
                    tintColor: palette.tealTint,
                  ),
                  TeacherMetricCard(
                    label: 'Completed',
                    value: '$completedCount',
                    icon: Icons.task_alt_rounded,
                    accentColor: palette.success,
                    tintColor: palette.greenTint,
                  ),
                  TeacherMetricCard(
                    label: 'Live now',
                    value: '$activeCount',
                    icon: Icons.sensors_rounded,
                    accentColor: palette.info,
                    tintColor: palette.blueTint,
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (_loading)
              const Column(
                children: [
                  TeacherSkeletonBox(height: 92),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 92),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 92),
                ],
              )
            else if (_error != null)
              TeacherErrorState(
                message: _error!,
                onRetry: () => _load(reset: true),
              )
            else if (visibleSessions.isEmpty)
              TeacherEmptyState(
                icon: Icons.history_toggle_off_rounded,
                title: 'No attendance sessions',
                message: _selectedClassId != null || _selectedStatus != null
                    ? 'No sessions match the selected filters.'
                    : 'Your conducted attendance sessions will appear here.',
                actionLabel:
                    _selectedClassId != null || _selectedStatus != null
                    ? 'Clear filters'
                    : 'Start attendance',
                onAction: () {
                  if (_selectedClassId != null || _selectedStatus != null) {
                    setState(() {
                      _selectedClassId = null;
                      _selectedStatus = null;
                    });
                    unawaited(_load(reset: true));
                  } else {
                    context.push('/teacher/attendance/create');
                  }
                },
              )
            else ...[
              ..._buildGroupedSessions(context, visibleSessions, palette),
              if (_hasNextPage)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton(
                    onPressed: _loadingMore ? null : () => _load(reset: false),
                    child: _loadingMore
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Load more sessions'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroupedSessions(
    BuildContext context,
    List<Map<String, dynamic>> sessions,
    TeacherPalette palette,
  ) {
    final widgets = <Widget>[];
    String? currentGroup;

    for (final session in sessions) {
      final group = teacherDateGroupLabel(
        session['startsAt'] ?? session['createdAt'],
      );
      if (group != currentGroup) {
        currentGroup = group;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text(
              group,
              style: TeacherTypography.supporting.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
                letterSpacing: 0.3,
              ),
            ),
          ),
        );
      }

      widgets.add(_HistorySessionCard(session: session, palette: palette));
      widgets.add(const SizedBox(height: 10));
    }

    return widgets;
  }

  String _classLabel(Map<String, dynamic> cls) {
    final name = teacherDisplayName(teacherString(cls['name'], 'Class'));
    final div = teacherString(cls['division'] ?? cls['section']);
    return div.isNotEmpty ? '$name ($div)' : name;
  }
}

class _HistorySessionCard extends StatelessWidget {
  const _HistorySessionCard({required this.session, required this.palette});

  final Map<String, dynamic> session;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final sessionId = teacherString(session['id'] ?? session['_id']);
    final cs = teacherMap(session['classSubject']);
    final subject = teacherMap(cs['subject'] ?? session['subject']);
    final schoolClass = teacherMap(
      cs['schoolClass'] ?? session['schoolClass'] ?? session['class'],
    );

    final subjectName = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final className = teacherDisplayName(
      teacherString(schoolClass['name'], 'Class'),
    );
    final division = teacherString(
      schoolClass['division'] ?? schoolClass['section'],
    );
    final fullClassName =
        division.isNotEmpty ? '$className ($division)' : className;
    final recordsCount = teacherInt(
      teacherMap(session['_count'])['records'] ?? session['presentCount'],
    );
    final status = teacherString(session['status'], 'COMPLETED').toUpperCase();
    final sessionCode = teacherString(session['sessionCode']);
    final startsAt = session['startsAt'] ?? session['createdAt'];

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: sessionId.isEmpty
          ? null
          : () => context.push('/teacher/attendance/sessions/$sessionId'),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TeacherTypography.cardHeading.copyWith(
                        fontSize: 16,
                        color: palette.textPrimary,
                      ),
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
              TeacherStatusBadge.session(context, status, compact: true),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 14,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    teacherTime(startsAt),
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.fact_check_outlined,
                    size: 14,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$recordsCount ${recordsCount == 1 ? 'record' : 'records'}',
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 12,
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (sessionCode.isNotEmpty)
                Text(
                  'Code: $sessionCode',
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 11.5,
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
