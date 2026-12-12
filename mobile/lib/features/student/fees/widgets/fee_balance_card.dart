import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_overview.dart';
import '../utils/fee_formatters.dart';
import 'fee_status_badge.dart';

class FeeBalanceCard extends StatelessWidget {
  const FeeBalanceCard({
    super.key,
    required this.summary,
    this.title = 'Outstanding balance',
  });

  final FeeSummary summary;
  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final currency = summary.currency;
    final progress = summary.payableMinor == 0
        ? (summary.assignmentCount > 0 ? 1.0 : 0.0)
        : (summary.paidMinor / summary.payableMinor).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        gradient: palette.header,
        borderRadius: BorderRadius.circular(20),
        boxShadow: palette.cardShadow,
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (summary.status != 'NO_FEES')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    feeStatusLabel(summary.status),
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatInrMinor(summary.outstandingMinor, currency: currency),
              style: StudentTypography.numericMetric.copyWith(
                color: Colors.white,
                fontSize: 34,
              ),
            ),
          ),
          if (summary.overdueMinor > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.rose.withValues(alpha: palette.dark ? 0.92 : 0.96),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: palette.error,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Overdue: ${formatInrMinor(summary.overdueMinor, currency: currency)}',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Payment progress',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              Text(
                '${summary.completionPercent}%',
                style: StudentTypography.secondaryInfo.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              semanticsLabel: 'Payment progress',
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _HeroMetric(
                  label: 'Total payable',
                  value: formatInrMinor(summary.payableMinor, currency: currency),
                ),
                _HeroMetric(
                  label: 'Total paid',
                  value: formatInrMinor(summary.paidMinor, currency: currency),
                ),
                if (summary.concessionsMinor > 0)
                  _HeroMetric(
                    label: 'Concessions',
                    value: '-${formatInrMinor(summary.concessionsMinor, currency: currency)}',
                  ),
                if (summary.chargesMinor > 0)
                  _HeroMetric(
                    label: 'Charges',
                    value: '+${formatInrMinor(summary.chargesMinor, currency: currency)}',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: StudentTypography.secondaryInfo.copyWith(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 11.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: StudentTypography.cardTitle.copyWith(
            color: Colors.white,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class FeeAssignmentSummaryBanner extends StatelessWidget {
  const FeeAssignmentSummaryBanner({
    super.key,
    required this.payableMinor,
    required this.paidMinor,
    required this.outstandingMinor,
    required this.overdueMinor,
    required this.currency,
    required this.status,
  });

  final int payableMinor;
  final int paidMinor;
  final int outstandingMinor;
  final int overdueMinor;
  final String currency;
  final String status;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final pct = payableMinor == 0
        ? 100
        : ((paidMinor * 100) / payableMinor).round().clamp(0, 100);
    return StudentSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Outstanding balance',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatInrMinor(outstandingMinor, currency: currency),
                    style: StudentTypography.numericMetric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 28,
                    ),
                  ),
                ],
              ),
              FeeStatusBadge(status: status),
            ],
          ),
          if (overdueMinor > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Overdue amount: ${formatInrMinor(overdueMinor, currency: currency)}',
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: payableMinor == 0
                        ? 1.0
                        : (paidMinor / payableMinor).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: palette.divider,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      outstandingMinor == 0 ? palette.success : palette.teal,
                    ),
                    semanticsLabel: 'Payment progress',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$pct%',
                style: StudentTypography.secondaryInfo.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
