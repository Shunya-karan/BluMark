import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../presentation/widgets/teacher_ui.dart';

class TodayClassesCard extends StatelessWidget {
  const TodayClassesCard({
    super.key,
    required this.data,
    this.hidePastSlots = false,
    this.onStartAttendance,
  });

  final Map<String, dynamic> data;
  final bool hidePastSlots;
  final void Function(String classSubjectId, String? timetableSlotId)?
      onStartAttendance;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final rawList = data['todaySchedule'] ??
        data['schedule'] ??
        data['timetable'] ??
        data['data'];
    final allSlots = teacherMaps(rawList);

    if (allSlots.isEmpty) {
      return const TeacherEmptyState(
        icon: Icons.event_available_rounded,
        title: 'No classes scheduled today',
        message: 'Your timetable has no teaching periods scheduled for today.',
      );
    }

    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;

    final visibleSlots = hidePastSlots
        ? allSlots.where((slot) {
            final endMins = _parseMinutes(slot['endTime']);
            return endMins == null || endMins > nowMinutes;
          }).toList()
        : allSlots;

    if (visibleSlots.isEmpty) {
      return const TeacherEmptyState(
        icon: Icons.task_alt_rounded,
        title: 'All scheduled classes completed',
        message: 'You have finished all teaching periods scheduled for today.',
      );
    }

    String? nextUpcomingId;
    for (final slot in visibleSlots) {
      final startMins = _parseMinutes(slot['startTime']);
      final endMins = _parseMinutes(slot['endTime']);
      final isOngoing = startMins != null &&
          endMins != null &&
          nowMinutes >= startMins &&
          nowMinutes < endMins;
      if (isOngoing) continue;
      if (startMins == null || startMins > nowMinutes) {
        nextUpcomingId = slot['id']?.toString() ?? slot.hashCode.toString();
        break;
      }
    }

    return Column(
      children: [
        for (var i = 0; i < visibleSlots.length; i++) ...[
          _TodaySlotTile(
            slot: visibleSlots[i],
            isOngoing: _isOngoing(visibleSlots[i], nowMinutes),
            isNext: (visibleSlots[i]['id']?.toString() ??
                    visibleSlots[i].hashCode.toString()) ==
                nextUpcomingId,
            palette: palette,
            onStartAttendance: onStartAttendance,
          ),
          if (i < visibleSlots.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  static bool _isOngoing(Map<String, dynamic> slot, int nowMinutes) {
    final startMins = _parseMinutes(slot['startTime']);
    final endMins = _parseMinutes(slot['endTime']);
    return startMins != null &&
        endMins != null &&
        nowMinutes >= startMins &&
        nowMinutes < endMins;
  }

  static int? _parseMinutes(Object? raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    if (text.contains('T')) {
      final dt = DateTime.tryParse(text)?.toLocal();
      if (dt == null) return null;
      return dt.hour * 60 + dt.minute;
    }
    final parts = text.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }
}

class _TodaySlotTile extends StatelessWidget {
  const _TodaySlotTile({
    required this.slot,
    required this.isOngoing,
    required this.isNext,
    required this.palette,
    this.onStartAttendance,
  });

  final Map<String, dynamic> slot;
  final bool isOngoing;
  final bool isNext;
  final TeacherPalette palette;
  final void Function(String classSubjectId, String? timetableSlotId)?
      onStartAttendance;

  @override
  Widget build(BuildContext context) {
    final classSubject = teacherMap(slot['classSubject']);
    final subject = teacherMap(
      classSubject['subject'] ?? slot['subject'],
    );
    final schoolClass = teacherMap(
      classSubject['schoolClass'] ?? slot['schoolClass'],
    );

    final subjectName = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final subjectCode = teacherString(subject['code']);
    final className = teacherDisplayName(teacherString(schoolClass['name']));
    final division = teacherString(
      schoolClass['division'] ?? schoolClass['section'],
    );
    final fullClassName = division.isNotEmpty && className.isNotEmpty
        ? '$className ($division)'
        : className;

    final startTime = teacherTime(slot['startTime']);
    final endTime = teacherTime(slot['endTime']);
    final room = teacherString(slot['room']);
    final classSubjectId = teacherString(
      classSubject['id'] ?? slot['classSubjectId'],
    );
    final slotId = teacherString(slot['id']);

    final highlight = isOngoing || isNext;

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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isOngoing
                      ? palette.greenTint
                      : highlight
                          ? palette.tealTint
                          : palette.neutralTint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  isOngoing ? Icons.play_circle_fill_rounded : Icons.schedule_rounded,
                  size: 20,
                  color: isOngoing
                      ? palette.success
                      : highlight
                          ? palette.primaryAction
                          : palette.textSecondary,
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
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (isOngoing) ...[
                          const SizedBox(width: 8),
                          TeacherStatusBadge(
                            label: 'Now',
                            foreground: palette.success,
                            background: palette.greenTint,
                            compact: true,
                          ),
                        ] else if (isNext) ...[
                          const SizedBox(width: 8),
                          TeacherStatusBadge(
                            label: 'Up next',
                            foreground: palette.primaryAction,
                            background: palette.tealTint,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    if (fullClassName.isNotEmpty || subjectCode.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (fullClassName.isNotEmpty) fullClassName,
                          if (subjectCode.isNotEmpty) subjectCode,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TeacherTypography.supporting.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.access_time_rounded,
                size: 14,
                color: palette.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$startTime – $endTime',
                  style: TeacherTypography.supporting.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (room.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    room,
                    style: TeacherTypography.supporting.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (classSubjectId.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: () {
                  if (onStartAttendance != null) {
                    onStartAttendance!(
                      classSubjectId,
                      slotId.isEmpty ? null : slotId,
                    );
                  } else {
                    final query = Uri(
                      path: '/teacher/attendance/create',
                      queryParameters: {
                        'classSubjectId': classSubjectId,
                        if (slotId.isNotEmpty) 'timetableSlotId': slotId,
                      },
                    ).toString();
                    context.push(query);
                  }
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
