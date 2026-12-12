import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_overview.dart';
import '../utils/fee_formatters.dart';
import 'fee_status_badge.dart';

class UpcomingPaymentCard extends StatelessWidget {
  const UpcomingPaymentCard({
    super.key,
    required this.summary,
    required this.onViewInstallments,
  });

  final FeeSummary summary;
  final ValueChanged<String> onViewInstallments;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final next = summary.nextInstallment;

    if (summary.assignmentCount == 0) {
      return const SizedBox.shrink();
    }

    if (next == null) {
      return StudentSurfaceCard(
        color: palette.green,
        borderColor: palette.success.withValues(alpha: 0.35),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: palette.success.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.verified_rounded,
                color: palette.success,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'All assigned fees paid',
                    style: StudentTypography.cardTitle.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'No upcoming installments are due.',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final isOverdue = next.isOverdue;
    final accent = isOverdue ? palette.error : palette.teal;
    final bg = isOverdue ? palette.rose : palette.surface;
    final delta = dueDateDeltaLabel(next.dueOn);

    return StudentSurfaceCard(
      color: bg,
      borderColor: accent.withValues(alpha: isOverdue ? 0.5 : 0.45),
      onTap: () => onViewInstallments(next.assignmentId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOverdue
                    ? Icons.error_outline_rounded
                    : Icons.event_available_rounded,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isOverdue ? 'Overdue installment' : 'Next payment due',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FeeStatusBadge(status: next.status, compact: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next.label,
                      style: StudentTypography.cardTitle.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      next.assignmentName,
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                formatInrMinor(next.outstandingMinor, currency: next.currency),
                style: StudentTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Due ${formatFeeCalendarDate(next.dueOn)}${delta.isEmpty ? '' : ' · $delta'}',
                style: StudentTypography.secondaryInfo.copyWith(
                  color: isOverdue ? palette.error : palette.textSecondary,
                  fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'View schedule',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.primary,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
