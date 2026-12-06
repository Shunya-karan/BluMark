import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class AttendanceOverviewCard extends StatelessWidget {
  const AttendanceOverviewCard({
    super.key,
    required this.attendance,
    this.reportingPeriod,
  });

  final Map<String, dynamic> attendance;
  final String? reportingPeriod;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final total = studentInt(attendance['totalSessions']);
    final attended = studentInt(attendance['presentSessions']);
    final absent = studentInt(attendance['absentSessions']);
    final raw = attendance['attendancePercentage'];
    final rate = total > 0 && raw is num
        ? raw.toDouble().clamp(0.0, 100.0)
        : null;
    final percentage = rate == null
        ? '—'
        : '${rate.toStringAsFixed(rate % 1 == 0 ? 0 : 1)}%';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: palette.header,
        boxShadow: [
          BoxShadow(
            color: (palette.dark ? Colors.black : const Color(0xff075985))
                .withValues(alpha: palette.dark ? 0.35 : 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0x3a0b1120), Color(0x180b1120)],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -26,
              top: -32,
              child: ExcludeSemantics(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 16,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overall attendance',
                              style: StudentTypography.secondaryInfo.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              percentage,
                              style: StudentTypography.numericMetric.copyWith(
                                color: Colors.white,
                                fontSize: 34,
                              ),
                            ),
                            if (reportingPeriod != null &&
                                reportingPeriod!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.date_range_rounded,
                                    size: 13,
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      reportingPeriod!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: StudentTypography.secondaryInfo
                                          .copyWith(
                                            color: Colors.white.withValues(
                                              alpha: 0.85,
                                            ),
                                            fontSize: 11.5,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 78,
                        height: 78,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(end: (rate ?? 0) / 100),
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 520),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, _) =>
                                  CircularProgressIndicator(
                                    value: value,
                                    strokeWidth: 7,
                                    strokeCap: StrokeCap.round,
                                    color: Colors.white,
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.22,
                                    ),
                                    semanticsLabel: 'Overall attendance rate',
                                  ),
                            ),
                            Center(
                              child: Icon(
                                total == 0
                                    ? Icons.hourglass_empty_rounded
                                    : Icons.analytics_outlined,
                                color: Colors.white.withValues(alpha: 0.9),
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact =
                            constraints.maxWidth < 260 ||
                            MediaQuery.textScalerOf(context).scale(1) > 1.35;
                        final stats = [
                          _OverviewStat(
                            label: 'Attended',
                            value: '$attended',
                            dotColor: const Color(0xff34d399),
                          ),
                          _OverviewStat(
                            label: 'Absent',
                            value: '$absent',
                            dotColor: const Color(0xfff87171),
                          ),
                          _OverviewStat(
                            label: 'Total counted',
                            value: '$total',
                            dotColor: const Color(0xff7dd3fc),
                          ),
                        ];
                        if (compact) {
                          return Column(
                            children: [
                              for (var i = 0; i < stats.length; i++) ...[
                                stats[i],
                                if (i < stats.length - 1)
                                  Divider(
                                    height: 12,
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                              ],
                            ],
                          );
                        }
                        return Row(
                          children: [
                            for (var i = 0; i < stats.length; i++) ...[
                              Expanded(child: stats[i]),
                              if (i < stats.length - 1)
                                Container(
                                  width: 1,
                                  height: 28,
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.label,
    required this.value,
    required this.dotColor,
  });

  final String label;
  final String value;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: StudentTypography.cardTitle.copyWith(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
