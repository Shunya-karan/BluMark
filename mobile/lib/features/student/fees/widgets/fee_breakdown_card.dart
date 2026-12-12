import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_assignment.dart';
import '../utils/fee_formatters.dart';

class FeeBreakdownCard extends StatelessWidget {
  const FeeBreakdownCard({super.key, required this.detail});

  final FeeAssignmentDetail detail;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final currency = detail.currency;

    return StudentSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Fee structure items',
            style: StudentTypography.cardTitle.copyWith(
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (detail.items.isEmpty)
            Text(
              'No itemized fee components were recorded on this assignment.',
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.textSecondary,
              ),
            )
          else
            for (var i = 0; i < detail.items.length; i++) ...[
              if (i > 0) Divider(height: 18, color: palette.divider),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.items[i].label,
                          style: StudentTypography.body.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _TagPill(label: detail.items[i].category),
                            if (!detail.items[i].mandatory)
                              _TagPill(label: 'Optional'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatInrMinor(
                      detail.items[i].amountMinor,
                      currency: currency,
                    ),
                    style: StudentTypography.body.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          const SizedBox(height: 14),
          Divider(height: 1, color: palette.divider),
          const SizedBox(height: 12),
          _ReconciliationRow(
            label: 'Base fee total',
            value: formatInrMinor(detail.originalMinor, currency: currency),
          ),
          if (detail.concessionsMinor > 0) ...[
            const SizedBox(height: 6),
            _ReconciliationRow(
              label: 'Concessions & waivers',
              value:
                  '-${formatInrMinor(detail.concessionsMinor, currency: currency)}',
              valueColor: palette.success,
            ),
          ],
          if (detail.chargesMinor > 0) ...[
            const SizedBox(height: 6),
            _ReconciliationRow(
              label: 'Additional charges',
              value:
                  '+${formatInrMinor(detail.chargesMinor, currency: currency)}',
              valueColor: palette.warning,
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.field,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: _ReconciliationRow(
              label: 'Net payable',
              value: formatInrMinor(detail.payableMinor, currency: currency),
              bold: true,
            ),
          ),
        ],
      ),
    );
  }
}

class FeeAdjustmentsCard extends StatelessWidget {
  const FeeAdjustmentsCard({super.key, required this.detail});

  final FeeAssignmentDetail detail;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final adjustments = detail.allAdjustments;
    if (adjustments.isEmpty) {
      return StudentSurfaceCard(
        child: Row(
          children: [
            Icon(Icons.tune_rounded, size: 20, color: palette.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No scholarships, waivers, concessions, or additional charges applied.',
                style: StudentTypography.secondaryInfo.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return StudentSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Adjustments (${adjustments.length})',
            style: StudentTypography.cardTitle.copyWith(
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < adjustments.length; i++) ...[
            if (i > 0) Divider(height: 18, color: palette.divider),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _TagPill(
                            label: adjustmentKindLabel(
                              adjustments[i].adjustment.kind,
                            ),
                            color: adjustments[i].adjustment.isCharge
                                ? palette.amber
                                : palette.green,
                            textColor: adjustments[i].adjustment.isCharge
                                ? palette.warning
                                : palette.success,
                          ),
                          Text(
                            adjustments[i].installmentLabel,
                            style: StudentTypography.secondaryInfo.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      if (adjustments[i].adjustment.reason.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          adjustments[i].adjustment.reason,
                          style: StudentTypography.body.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                      if (adjustments[i].adjustment.createdAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          studentDate(adjustments[i].adjustment.createdAt),
                          style: StudentTypography.secondaryInfo.copyWith(
                            color: palette.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${adjustments[i].adjustment.isCharge ? '+' : '-'}${formatInrMinor(adjustments[i].adjustment.amountMinor, currency: detail.currency)}',
                  style: StudentTypography.body.copyWith(
                    color: adjustments[i].adjustment.isCharge
                        ? palette.warning
                        : palette.success,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, this.color, this.textColor});

  final String label;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color ?? palette.field,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: (textColor ?? palette.border).withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        label,
        style: StudentTypography.secondaryInfo.copyWith(
          color: textColor ?? palette.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ReconciliationRow extends StatelessWidget {
  const _ReconciliationRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: StudentTypography.body.copyWith(
              color: bold ? palette.textPrimary : palette.textSecondary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: StudentTypography.body.copyWith(
            color: valueColor ?? palette.textPrimary,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
