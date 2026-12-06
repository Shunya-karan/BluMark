import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class TimetableSlotCard extends StatelessWidget {
  const TimetableSlotCard({
    super.key,
    required this.slot,
    required this.accentIndex,
    this.isLive = false,
    this.isUpNext = false,
  });

  final Map<String, dynamic> slot;
  final int accentIndex;
  final bool isLive;
  final bool isUpNext;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final subject = studentMap(slot['subject']);
    final teacher = studentMap(slot['teacher']);
    final schoolClass = studentMap(slot['schoolClass']);

    final subjectName = studentDisplayName(
      studentString(subject['name'], 'Class session'),
    );
    final subjectCode = studentString(subject['code']);
    final teacherName = studentDisplayName(studentString(teacher['fullName']));
    final room = studentString(slot['room']);
    final className = studentDisplayName(studentString(schoolClass['name']));

    final startTime = studentTime(slot['startTime']);
    final endTime = studentTime(slot['endTime']);

    final accents = [
      palette.teal,
      palette.blueAccent,
      palette.indigoAccent,
      palette.coralAccent,
    ];
    final accent = isLive
        ? palette.success
        : accents[accentIndex % accents.length];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    startTime,
                    style: StudentTypography.secondaryInfo.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isLive ? palette.success : palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    endTime,
                    style: StudentTypography.secondaryInfo.copyWith(
                      fontSize: 11,
                      color: palette.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: StudentSurfaceCard(
              padding: EdgeInsets.zero,
              radius: 16,
              borderColor: isLive
                  ? palette.success.withValues(alpha: 0.5)
                  : isUpNext
                  ? palette.teal.withValues(alpha: 0.45)
                  : null,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4.5, color: accent),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isLive || isUpNext || subjectCode.isNotEmpty) ...[
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (isLive)
                                    _StatusPill(
                                      label: 'In progress',
                                      fg: palette.success,
                                      bg: palette.green,
                                    )
                                  else if (isUpNext)
                                    _StatusPill(
                                      label: 'Up next',
                                      fg: palette.primary,
                                      bg: palette.secondarySurface,
                                    ),
                                  if (subjectCode.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.field,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: palette.border,
                                        ),
                                      ),
                                      child: Text(
                                        subjectCode,
                                        style: StudentTypography.secondaryInfo
                                            .copyWith(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.textSecondary,
                                            ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                            ],
                            Text(
                              subjectName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: StudentTypography.cardTitle.copyWith(
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (teacherName.isNotEmpty) ...[
                              Row(
                                children: [
                                  Icon(
                                    Icons.person_outline_rounded,
                                    size: 15,
                                    color: palette.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      teacherName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: StudentTypography.secondaryInfo
                                          .copyWith(
                                            color: palette.textSecondary,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                            ],
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                if (room.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.meeting_room_outlined,
                                        size: 15,
                                        color: palette.textSecondary,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        room.toLowerCase().startsWith('room')
                                            ? studentDisplayName(room)
                                            : 'Room $room',
                                        style: StudentTypography.secondaryInfo
                                            .copyWith(
                                              color: palette.textSecondary,
                                            ),
                                      ),
                                    ],
                                  ),
                                if (className.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.class_outlined,
                                        size: 14,
                                        color: palette.textMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          className,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: StudentTypography.secondaryInfo
                                              .copyWith(
                                                fontSize: 11.5,
                                                color: palette.textMuted,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.fg,
    required this.bg,
  });

  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      label,
      style: StudentTypography.secondaryInfo.copyWith(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: fg,
      ),
    ),
  );
}
