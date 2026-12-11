import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_bottom_navigation.dart';
import '../../presentation/widgets/teacher_navigation_drawer.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class TeacherTimetableScreen extends ConsumerStatefulWidget {
  const TeacherTimetableScreen({super.key});

  @override
  ConsumerState<TeacherTimetableScreen> createState() =>
      _TeacherTimetableScreenState();
}

class _TeacherTimetableScreenState
    extends ConsumerState<TeacherTimetableScreen> {
  static const _weekdays = [
    (1, 'Monday', 'Mon'),
    (2, 'Tuesday', 'Tue'),
    (3, 'Wednesday', 'Wed'),
    (4, 'Thursday', 'Thu'),
    (5, 'Friday', 'Fri'),
    (6, 'Saturday', 'Sat'),
    (7, 'Sunday', 'Sun'),
  ];

  int _selectedWeekday = DateTime.now().weekday; // 1 = Mon .. 7 = Sun
  int _weekOffset = 0;

  DateTime get _currentWeekMonday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today
        .subtract(Duration(days: today.weekday - 1))
        .add(Duration(days: _weekOffset * 7));
  }

  void _jumpToToday() {
    setState(() {
      _weekOffset = 0;
      _selectedWeekday = DateTime.now().weekday;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final timetableAsync = ref.watch(teacherTimetableProvider);
    final monday = _currentWeekMonday;
    final sunday = monday.add(const Duration(days: 6));
    final isCurrentWeek = _weekOffset == 0;
    final todayWeekday = DateTime.now().weekday;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text(
          'Timetable',
          style: TeacherTypography.largePageTitle.copyWith(
            fontSize: 22,
            color: palette.textPrimary,
          ),
        ),
        actions: [
          if (!isCurrentWeek || _selectedWeekday != todayWeekday)
            TextButton(
              onPressed: _jumpToToday,
              child: const Text('Today'),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(teacherTimetableProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: RefreshIndicator(
          color: palette.primaryAction,
          onRefresh: () async {
            ref.invalidate(teacherTimetableProvider);
          },
          child: timetableAsync.when(
            data: (data) {
              final rawMap = data['timetable'] is Map
                  ? teacherMap(data['timetable'])
                  : (data['data'] is Map ? teacherMap(data['data']) : data);

              final slotsByDay = <int, List<Map<String, dynamic>>>{};
              for (final day in _weekdays) {
                final list = teacherMaps(rawMap[day.$2] ?? rawMap['${day.$1}']);
                list.sort((a, b) {
                  final am = _parseMinutes(a['startTime']) ?? 0;
                  final bm = _parseMinutes(b['startTime']) ?? 0;
                  return am.compareTo(bm);
                });
                slotsByDay[day.$1] = list;
              }

              final daySlots = slotsByDay[_selectedWeekday] ?? const [];
              final totalWeeklySlots = slotsByDay.values.fold<int>(
                0,
                (sum, l) => sum + l.length,
              );

              final now = DateTime.now();
              final nowMinutes = now.hour * 60 + now.minute;
              final highlightToday =
                  isCurrentWeek && _selectedWeekday == todayWeekday;

              String? nextSlotKey;
              if (highlightToday) {
                for (final slot in daySlots) {
                  final s = _parseMinutes(slot['startTime']);
                  final e = _parseMinutes(slot['endTime']);
                  final ongoing =
                      s != null && e != null && nowMinutes >= s && nowMinutes < e;
                  if (!ongoing && (s == null || s > nowMinutes)) {
                    nextSlotKey =
                        slot['id']?.toString() ?? slot.hashCode.toString();
                    break;
                  }
                }
              }

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  isCompactPhone(context) ? 14 : 16,
                  10,
                  isCompactPhone(context) ? 14 : 16,
                  24,
                ),
                children: [
                  const TeacherResumeSessionBanner(),
                  // Week Navigator Bar
                  TeacherSurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous week',
                          onPressed: () => setState(() => _weekOffset--),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '${teacherShortDate(monday)} – ${teacherShortDate(sunday)}',
                                style: TeacherTypography.cardHeading.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                              Text(
                                isCurrentWeek
                                    ? 'Current week · $totalWeeklySlots weekly slots'
                                    : '${_weekOffset > 0 ? '+$_weekOffset' : '$_weekOffset'} wk · $totalWeeklySlots slots',
                                style: TeacherTypography.supporting.copyWith(
                                  fontSize: 11.5,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next week',
                          onPressed: () => setState(() => _weekOffset++),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 7-Day Selector Strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < _weekdays.length; i++) ...[
                          _DayPill(
                            shortName: _weekdays[i].$3,
                            dayNumber:
                                monday.add(Duration(days: i)).day.toString(),
                            slotCount:
                                (slotsByDay[_weekdays[i].$1] ?? const []).length,
                            selected: _selectedWeekday == _weekdays[i].$1,
                            isToday:
                                isCurrentWeek &&
                                _weekdays[i].$1 == todayWeekday,
                            palette: palette,
                            onTap: () => setState(
                              () => _selectedWeekday = _weekdays[i].$1,
                            ),
                          ),
                          if (i < _weekdays.length - 1) const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  TeacherSectionHeading(
                    title: _weekdays
                        .firstWhere((d) => d.$1 == _selectedWeekday)
                        .$2,
                    subtitle: teacherDate(
                      monday.add(Duration(days: _selectedWeekday - 1)),
                    ),
                  ),
                  const SizedBox(height: 10),

                  if (daySlots.isEmpty)
                    const TeacherEmptyState(
                      icon: Icons.event_available_rounded,
                      title: 'No periods scheduled',
                      message:
                          'There are no timetable periods scheduled for this day.',
                    )
                  else
                    for (var i = 0; i < daySlots.length; i++) ...[
                      _TimetableSlotCard(
                        slot: daySlots[i],
                        hasOverlap: _hasOverlap(daySlots, i),
                        isOngoing:
                            highlightToday && _isOngoing(daySlots[i], nowMinutes),
                        isNext:
                            highlightToday &&
                            (daySlots[i]['id']?.toString() ??
                                    daySlots[i].hashCode.toString()) ==
                                nextSlotKey,
                        palette: palette,
                      ),
                      if (i < daySlots.length - 1) const SizedBox(height: 12),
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
                    'Failed to load your weekly timetable.',
                  ),
                  onRetry: () => ref.invalidate(teacherTimetableProvider),
                ),
              ],
            ),
          ),
        ),
      ),
      endDrawer: const TeacherNavigationDrawer(),
      bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 3),
    );
  }

  static int? _parseMinutes(Object? raw) {
    if (raw == null) return null;
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    if (str.contains('T')) {
      final dt = DateTime.tryParse(str)?.toLocal();
      if (dt == null) return null;
      return dt.hour * 60 + dt.minute;
    }
    final parts = str.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  static bool _isOngoing(Map<String, dynamic> slot, int nowMinutes) {
    final s = _parseMinutes(slot['startTime']);
    final e = _parseMinutes(slot['endTime']);
    return s != null && e != null && nowMinutes >= s && nowMinutes < e;
  }

  static bool _hasOverlap(List<Map<String, dynamic>> slots, int index) {
    final s = _parseMinutes(slots[index]['startTime']);
    final e = _parseMinutes(slots[index]['endTime']);
    if (s == null || e == null) return false;
    for (var j = 0; j < slots.length; j++) {
      if (j == index) continue;
      final os = _parseMinutes(slots[j]['startTime']);
      final oe = _parseMinutes(slots[j]['endTime']);
      if (os != null && oe != null && s < oe && os < e) return true;
    }
    return false;
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.shortName,
    required this.dayNumber,
    required this.slotCount,
    required this.selected,
    required this.isToday,
    required this.palette,
    required this.onTap,
  });

  final String shortName;
  final String dayNumber;
  final int slotCount;
  final bool selected;
  final bool isToday;
  final TeacherPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 58,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? palette.primaryAction : palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? palette.primaryAction
                : isToday
                ? palette.brandAccent
                : palette.border,
            width: isToday && !selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              shortName,
              style: TeacherTypography.supporting.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : palette.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              dayNumber,
              style: TeacherTypography.cardHeading.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.22)
                    : (slotCount > 0 ? palette.tealTint : palette.neutralTint),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$slotCount',
                style: TextStyle(
                  fontFamily: teacherFontFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : (slotCount > 0
                            ? palette.primaryAction
                            : palette.textMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimetableSlotCard extends StatelessWidget {
  const _TimetableSlotCard({
    required this.slot,
    required this.hasOverlap,
    required this.isOngoing,
    required this.isNext,
    required this.palette,
  });

  final Map<String, dynamic> slot;
  final bool hasOverlap;
  final bool isOngoing;
  final bool isNext;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final cs = teacherMap(slot['classSubject']);
    final subject = teacherMap(cs['subject'] ?? slot['subject']);
    final schoolClass = teacherMap(
      cs['schoolClass'] ?? slot['schoolClass'] ?? slot['class'],
    );

    final subjectName = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final subjectCode = teacherString(subject['code']);
    final className = teacherDisplayName(
      teacherString(schoolClass['name'], 'Class'),
    );
    final division = teacherString(
      schoolClass['division'] ?? schoolClass['section'],
    );
    final fullClassName =
        division.isNotEmpty ? '$className ($division)' : className;
    final start = teacherTime(slot['startTime']);
    final end = teacherTime(slot['endTime']);
    final room = teacherString(slot['room']);
    final classSubjectId = teacherString(cs['id'] ?? slot['classSubjectId']);
    final slotId = teacherString(slot['id']);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      borderColor: isOngoing
          ? palette.success.withValues(alpha: 0.65)
          : isNext
          ? palette.brandAccent.withValues(alpha: 0.6)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isOngoing ? palette.greenTint : palette.tealTint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Column(
                  children: [
                    Text(
                      start,
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isOngoing
                            ? palette.success
                            : palette.primaryAction,
                      ),
                    ),
                    Text(
                      'to',
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 10,
                        color: palette.textSecondary,
                      ),
                    ),
                    Text(
                      end,
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isOngoing
                            ? palette.success
                            : palette.primaryAction,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            subjectName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TeacherTypography.cardHeading.copyWith(
                              fontSize: 15.5,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (isOngoing) ...[
                          const SizedBox(width: 6),
                          TeacherStatusBadge(
                            label: 'Now',
                            foreground: palette.success,
                            background: palette.greenTint,
                            compact: true,
                          ),
                        ] else if (isNext) ...[
                          const SizedBox(width: 6),
                          TeacherStatusBadge(
                            label: 'Up next',
                            foreground: palette.primaryAction,
                            background: palette.tealTint,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        fullClassName,
                        if (subjectCode.isNotEmpty) subjectCode,
                      ].join(' · '),
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    if (room.isNotEmpty || hasOverlap) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (room.isNotEmpty)
                            TeacherStatusBadge(
                              label: room,
                              foreground: palette.info,
                              background: palette.blueTint,
                              icon: Icons.location_on_outlined,
                              compact: true,
                            ),
                          if (hasOverlap)
                            TeacherStatusBadge(
                              label: 'Overlapping time',
                              foreground: palette.warning,
                              background: palette.amberTint,
                              compact: true,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (classSubjectId.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: () {
                  final uri = Uri(
                    path: '/teacher/attendance/create',
                    queryParameters: {
                      'classSubjectId': classSubjectId,
                      if (slotId.isNotEmpty) 'timetableSlotId': slotId,
                    },
                  ).toString();
                  context.push(uri);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: palette.tealTint,
                  foregroundColor: palette.primaryAction,
                  minimumSize: const Size(44, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
                icon: const Icon(Icons.bluetooth_searching_rounded, size: 16),
                label: const Text('Start attendance'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
