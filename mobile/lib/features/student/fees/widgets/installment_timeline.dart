import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_installment.dart';
import '../utils/fee_formatters.dart';
import 'fee_status_badge.dart';

class InstallmentTimeline extends StatelessWidget {
  const InstallmentTimeline({
    super.key,
    required this.installments,
    required this.currency,
  });

  final List<FeeInstallment> installments;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final nextId = installments
        .where((item) => !item.isPaid)
        .firstOrNull
        ?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < installments.length; i++)
          _TimelineItem(
            installment: installments[i],
            currency: currency,
            isFirst: i == 0,
            isLast: i == installments.length - 1,
            isNextDue: installments[i].id == nextId && nextId != null,
            palette: palette,
          ),
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.installment,
    required this.currency,
    required this.isFirst,
    required this.isLast,
    required this.isNextDue,
    required this.palette,
  });

  final FeeInstallment installment;
  final String currency;
  final bool isFirst;
  final bool isLast;
  final bool isNextDue;
  final StudentPalette palette;

  @override
  Widget build(BuildContext context) {
    final isPaid = installment.isPaid;
    final isOverdue = installment.isOverdue;
    final dotColor = isPaid
        ? palette.success
        : isOverdue
        ? palette.error
        : isNextDue
        ? palette.teal
        : palette.border;
    final delta = isPaid ? '' : dueDateDeltaLabel(installment.dueOn);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: 2,
                    color: isFirst ? Colors.transparent : palette.divider,
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isPaid
                        ? palette.green
                        : isOverdue
                        ? palette.rose
                        : isNextDue
                        ? palette.active
                        : palette.surface,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                  child: Icon(
                    isPaid
                        ? Icons.check_rounded
                        : isOverdue
                        ? Icons.priority_high_rounded
                        : Icons.circle,
                    size: isPaid || isOverdue ? 14 : 8,
                    color: isPaid
                        ? palette.success
                        : isOverdue
                        ? palette.error
                        : isNextDue
                        ? palette.teal
                        : palette.textMuted,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast ? Colors.transparent : palette.divider,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StudentSurfaceCard(
                borderColor: isOverdue
                    ? palette.error.withValues(alpha: 0.45)
                    : isNextDue
                    ? palette.teal.withValues(alpha: 0.5)
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            installment.label,
                            style: StudentTypography.cardTitle.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FeeStatusBadge(
                          status: installment.status,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Due ${formatFeeCalendarDate(installment.dueOn)}${delta.isEmpty ? '' : ' · $delta'}',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: isOverdue ? palette.error : palette.textSecondary,
                        fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _InstMetric(
                          label: installment.originalMinor !=
                                  installment.payableMinor
                              ? 'Adjusted payable'
                              : 'Payable',
                          value: formatInrMinor(
                            installment.payableMinor,
                            currency: currency,
                          ),
                        ),
                        _InstMetric(
                          label: 'Paid',
                          value: formatInrMinor(
                            installment.paidMinor,
                            currency: currency,
                          ),
                        ),
                        _InstMetric(
                          label: 'Remaining',
                          value: formatInrMinor(
                            installment.outstandingMinor,
                            currency: currency,
                          ),
                          valueColor: isOverdue
                              ? palette.error
                              : isPaid
                              ? palette.success
                              : palette.textPrimary,
                        ),
                      ],
                    ),
                    if (installment.originalMinor != installment.payableMinor ||
                        installment.hasAdjustments) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Original: ${formatInrMinor(installment.originalMinor, currency: currency)}'
                        '${installment.concessionsMinor > 0 ? ' · Concessions: -${formatInrMinor(installment.concessionsMinor, currency: currency)}' : ''}'
                        '${installment.chargesMinor > 0 ? ' · Charges: +${formatInrMinor(installment.chargesMinor, currency: currency)}' : ''}',
                        style: StudentTypography.secondaryInfo.copyWith(
                          color: palette.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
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

class _InstMetric extends StatelessWidget {
  const _InstMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
            color: valueColor ?? palette.textPrimary,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
