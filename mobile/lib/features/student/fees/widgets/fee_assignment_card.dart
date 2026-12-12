import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_assignment.dart';
import '../utils/fee_formatters.dart';
import 'fee_status_badge.dart';

class FeeAssignmentCard extends StatelessWidget {
  const FeeAssignmentCard({
    super.key,
    required this.assignment,
    required this.onTap,
  });

  final FeeAssignmentSummary assignment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final currency = assignment.currency;
    final progress = assignment.payableMinor == 0
        ? 1.0
        : (assignment.paidMinor / assignment.payableMinor).clamp(0.0, 1.0);

    return StudentSurfaceCard(
      onTap: onTap,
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
                  color: palette.lightTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: palette.teal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment.name,
                      style: StudentTypography.cardTitle.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (assignment.academicYear.isNotEmpty)
                          assignment.academicYear,
                        if (assignment.className.isNotEmpty)
                          studentDisplayName(assignment.className),
                      ].join(' · '),
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FeeStatusBadge(
                status: assignment.overdueMinor > 0
                    ? 'OVERDUE'
                    : assignment.status,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: palette.divider,
              valueColor: AlwaysStoppedAnimation<Color>(
                assignment.outstandingMinor == 0
                    ? palette.success
                    : assignment.overdueMinor > 0
                    ? palette.error
                    : palette.teal,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _MiniMetric(
                label: 'Payable',
                value: formatInrMinor(
                  assignment.payableMinor,
                  currency: currency,
                ),
              ),
              _MiniMetric(
                label: 'Paid',
                value: formatInrMinor(assignment.paidMinor, currency: currency),
              ),
              _MiniMetric(
                label: 'Remaining',
                value: formatInrMinor(
                  assignment.outstandingMinor,
                  currency: currency,
                ),
                highlightColor: assignment.overdueMinor > 0
                    ? palette.error
                    : assignment.outstandingMinor == 0
                    ? palette.success
                    : palette.textPrimary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: palette.divider),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  assignment.nextDueOn != null
                      ? 'Next due: ${formatFeeCalendarDate(assignment.nextDueOn)}'
                      : assignment.installmentCount > 0
                      ? '${assignment.paidInstallmentCount}/${assignment.installmentCount} installments paid'
                      : 'Tap to view details',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
              Text(
                'Details',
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
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  final String label;
  final String value;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: StudentTypography.secondaryInfo.copyWith(
            color: palette.textSecondary,
            fontSize: 11.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: StudentTypography.body.copyWith(
            color: highlightColor ?? palette.textPrimary,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
