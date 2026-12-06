import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class TodayTimetableCard extends StatelessWidget {
  const TodayTimetableCard({
    super.key,
    required this.slot,
    this.dashboardIndex,
  });

  final Map<String, dynamic> slot;
  final int? dashboardIndex;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final subject = studentMap(slot['subject']);
    final teacher = studentMap(slot['teacher']);
    final occurrence = DateTime.tryParse(
      studentString(slot['nextOccurrence']),
    )?.toLocal();
    final room = studentString(slot['room']);
    final subjectName = studentDisplayName(
      studentString(subject['name'], 'Class'),
    );
    final subjectCode = studentString(subject['code']);
    final teacherName = studentDisplayName(studentString(teacher['fullName']));
    final timeRange =
        '${studentTime(slot['startTime'])} – ${studentTime(slot['endTime'])}';

    final accents = [
      palette.teal,
      palette.blueAccent,
      palette.indigoAccent,
      palette.coralAccent,
    ];
    final accent = accents[(dashboardIndex ?? 0) % accents.length];
    final isToday =
        occurrence != null && DateUtils.isSameDay(occurrence, DateTime.now());
    final isNext = dashboardIndex == 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StudentSurfaceCard(
        padding: EdgeInsets.zero,
        radius: 16,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (occurrence != null) ...[
                        Container(
                          width: 54,
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isToday
                                ? palette.lightTeal
                                : palette.lightBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isToday
                                    ? 'TODAY'
                                    : _monthShort(occurrence.month).toUpperCase(),
                                style: StudentTypography.secondaryInfo.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isToday
                                      ? palette.teal
                                      : palette.blueAccent,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${occurrence.day}',
                                style: StudentTypography.cardTitle.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (isNext)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.secondarySurface,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      'Next class',
                                      style: StudentTypography.secondaryInfo
                                          .copyWith(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: palette.primary,
                                          ),
                                    ),
                                  ),
                                if (subjectCode.isNotEmpty)
                                  Text(
                                    subjectCode,
                                    style: StudentTypography.secondaryInfo
                                        .copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: palette.textSecondary,
                                        ),
                                  ),
                              ],
                            ),
                            if (isNext || subjectCode.isNotEmpty)
                              const SizedBox(height: 4),
                            Text(
                              subjectName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: StudentTypography.cardTitle.copyWith(
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 14,
                                  color: palette.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    timeRange,
                                    style: StudentTypography.secondaryInfo
                                        .copyWith(color: palette.textSecondary),
                                  ),
                                ),
                              ],
                            ),
                            if (teacherName.isNotEmpty || room.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  if (teacherName.isNotEmpty)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.person_outline_rounded,
                                          size: 14,
                                          color: palette.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            teacherName,
                                            style: StudentTypography
                                                .secondaryInfo
                                                .copyWith(
                                                  color: palette.textSecondary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (room.isNotEmpty)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.meeting_room_outlined,
                                          size: 14,
                                          color: palette.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          room.toLowerCase().startsWith('room')
                                              ? studentDisplayName(room)
                                              : 'Room $room',
                                          style: StudentTypography
                                              .secondaryInfo
                                              .copyWith(
                                                color: palette.textSecondary,
                                              ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _monthShort(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];
}
