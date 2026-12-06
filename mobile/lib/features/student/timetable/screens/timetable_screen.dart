import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/timetable_slot_card.dart';
import '../widgets/weekday_selector.dart';

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  int _day = DateTime.now().weekday;
  int _weekOffset = 0;

  DateTime _currentWeekStart() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.subtract(Duration(days: today.weekday - 1)).add(
      Duration(days: _weekOffset * 7),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final weekStart = _currentWeekStart();
    final weekEnd = weekStart.add(const Duration(days: 6));
    final selectedDate = weekStart.add(Duration(days: _day - 1));
    final now = DateTime.now();
    final isViewingToday = DateUtils.isSameDay(selectedDate, now);

    return StudentAsyncPage(
      value: ref.watch(timetableProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 4)),
      onRefresh: () async => ref.invalidate(timetableProvider),
      builder: (data) {
        final allSlots = studentMaps(data['slots']);
        final classCounts = <int, int>{};
        for (final slot in allSlots) {
          final w = studentInt(slot['weekday']);
          classCounts[w] = (classCounts[w] ?? 0) + 1;
        }

        final daySlots = allSlots
            .where((slot) => studentInt(slot['weekday']) == _day)
            .toList()
          ..sort((a, b) => _minutesOfDay(a['startTime']).compareTo(
                _minutesOfDay(b['startTime']),
              ));

        final nowMinutes = now.hour * 60 + now.minute;
        String? upNextId;
        if (isViewingToday) {
          for (final slot in daySlots) {
            final start = _minutesOfDay(slot['startTime']);
            if (start > nowMinutes) {
              upNextId = studentString(slot['id']);
              break;
            }
          }
        }

        return StudentPage(
          title: 'Timetable',
          subtitle: 'Weekly academic schedule',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Week navigation bar
              StudentSurfaceCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                radius: 16,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous week',
                      onPressed: () => setState(() => _weekOffset -= 1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            '${studentShortDate(weekStart)} – ${studentShortDate(weekEnd)}, ${weekEnd.year}',
                            textAlign: TextAlign.center,
                            style: StudentTypography.cardTitle.copyWith(
                              fontSize: 14,
                              color: palette.textPrimary,
                            ),
                          ),
                          if (_weekOffset != 0)
                            GestureDetector(
                              onTap: () => setState(() {
                                _weekOffset = 0;
                                _day = DateTime.now().weekday;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  'Jump to today',
                                  style: StudentTypography.secondaryInfo
                                      .copyWith(
                                        fontSize: 11.5,
                                        color: palette.teal,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next week',
                      onPressed: () => setState(() => _weekOffset += 1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              WeekdaySelector(
                selected: _day,
                weekStart: weekStart,
                classCounts: classCounts,
                onChanged: (day) => setState(() => _day = day),
              ),
              const SizedBox(height: 20),
              StudentSectionTitle(
                title: isViewingToday
                    ? 'Today’s classes'
                    : '${_weekdayFull(_day)}, ${studentShortDate(selectedDate)}',
                subtitle: daySlots.isEmpty
                    ? null
                    : '${daySlots.length} ${daySlots.length == 1 ? 'class' : 'classes'} scheduled',
              ),
              if (daySlots.isEmpty)
                const StudentEmptyCard(
                  icon: Icons.event_available_outlined,
                  title: 'No classes scheduled',
                  message:
                      'There are no classes on this day. Select another day to view your schedule.',
                )
              else
                for (var i = 0; i < daySlots.length; i++)
                  TimetableSlotCard(
                    slot: daySlots[i],
                    accentIndex: i,
                    isLive:
                        isViewingToday &&
                        nowMinutes >= _minutesOfDay(daySlots[i]['startTime']) &&
                        nowMinutes < _minutesOfDay(daySlots[i]['endTime']),
                    isUpNext:
                        isViewingToday &&
                        upNextId != null &&
                        studentString(daySlots[i]['id']) == upNextId,
                  ),
            ],
          ),
        );
      },
    );
  }

  static int _minutesOfDay(Object? raw) {
    final dt = DateTime.tryParse(studentString(raw))?.toLocal();
    if (dt == null) return 0;
    return dt.hour * 60 + dt.minute;
  }

  static String _weekdayFull(int day) => const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][(day - 1).clamp(0, 6)];
}
