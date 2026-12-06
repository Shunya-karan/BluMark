import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class AttendanceSummaryCard extends StatelessWidget {
  const AttendanceSummaryCard({
    super.key,
    required this.attendance,
    this.onDetails,
  });

  final Map<String, dynamic> attendance;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final count = studentInt(attendance['totalSessions']);
    final raw = attendance['attendancePercentage'];
    final rate = count > 0 && raw is num
        ? raw.toDouble().clamp(0.0, 100.0)
        : null;
    final percentage = rate == null
        ? '—'
        : '${rate.toStringAsFixed(rate % 1 == 0 ? 0 : 1)}%';
    final attended = studentInt(attendance['presentSessions']);
    final absent = studentInt(attendance['absentSessions']);
    final lateCount = attendance['lateSessions'] != null
        ? studentInt(attendance['lateSessions'])
        : null;

    return StudentSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Overall attendance',
                      style: StudentTypography.cardTitle.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    if (count > 0)
                      Text(
                        '$count counted sessions',
                        style: StudentTypography.secondaryInfo.copyWith(
                          color: palette.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (onDetails != null)
                TextButton.icon(
                  onPressed: onDetails,
                  style: TextButton.styleFrom(
                    backgroundColor: palette.secondarySurface.withValues(
                      alpha: palette.dark ? 0.65 : 0.7,
                    ),
                    foregroundColor: palette.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Text('View details'),
                  label: const Icon(Icons.arrow_forward_rounded, size: 15),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (count == 0)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.field,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.insights_rounded,
                    color: palette.teal,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'No attendance sessions recorded yet.',
                      style: StudentTypography.body.copyWith(
                        color: palette.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final stack =
                    constraints.maxWidth < 290 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.35;

                final ring = SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: (rate ?? 0) / 100),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 520),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => CircularProgressIndicator(
                          value: value,
                          strokeWidth: 8,
                          strokeCap: StrokeCap.round,
                          color: palette.teal,
                          backgroundColor: palette.border,
                          semanticsLabel: 'Attendance progress',
                        ),
                      ),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              percentage,
                              style: StudentTypography.numericMetric.copyWith(
                                fontSize: 22,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                final metrics = Column(
                  children: [
                    _MetricRow(
                      label: 'Attended',
                      value: attended,
                      dotColor: palette.success,
                      tintColor: palette.green,
                    ),
                    const SizedBox(height: 6),
                    _MetricRow(
                      label: 'Absent',
                      value: absent,
                      dotColor: palette.error,
                      tintColor: palette.rose,
                    ),
                    const SizedBox(height: 6),
                    _MetricRow(
                      label: 'Total sessions',
                      value: count,
                      dotColor: palette.info,
                      tintColor: palette.lightBlue,
                    ),
                    if (lateCount != null && lateCount > 0) ...[
                      const SizedBox(height: 6),
                      _MetricRow(
                        label: 'Late',
                        value: lateCount,
                        dotColor: palette.warning,
                        tintColor: palette.amber,
                      ),
                    ],
                  ],
                );

                if (stack) {
                  return Column(
                    children: [
                      Center(child: ring),
                      const SizedBox(height: 14),
                      metrics,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ring,
                    const SizedBox(width: 16),
                    Expanded(child: metrics),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.dotColor,
    required this.tintColor,
  });

  final String label;
  final int value;
  final Color dotColor;
  final Color tintColor;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '$value',
            style: StudentTypography.cardTitle.copyWith(
              color: palette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
