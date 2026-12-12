import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_payment.dart';
import '../utils/fee_formatters.dart';
import 'fee_status_badge.dart';

class PaymentHistoryCard extends StatelessWidget {
  const PaymentHistoryCard({
    super.key,
    required this.payment,
    required this.onTap,
    this.onDownloadReceipt,
    this.isDownloading = false,
    this.downloadDisabled = false,
  });

  final FeePaymentItem payment;
  final VoidCallback onTap;
  final VoidCallback? onDownloadReceipt;
  final bool isDownloading;
  final bool downloadDisabled;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);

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
                  color: payment.isReversed
                      ? palette.rose
                      : payment.isPending
                      ? palette.amber
                      : palette.lightTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  paymentMethodIcon(payment.method),
                  color: payment.isReversed
                      ? palette.error
                      : payment.isPending
                      ? palette.warning
                      : palette.teal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatInrMinor(
                        payment.amountMinor,
                        currency: payment.currency,
                      ),
                      style: StudentTypography.sectionHeading.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        decoration: payment.isReversed
                            ? TextDecoration.lineThrough
                            : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatFeeCalendarDate(payment.paidOn)} · ${paymentMethodLabel(payment.method)}',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FeeStatusBadge(status: payment.status, compact: true),
            ],
          ),
          if (payment.structureName.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '${payment.structureName}${payment.academicYear.isEmpty ? '' : ' · ${payment.academicYear}'}',
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ],
          if (payment.isPending) ...[
            const SizedBox(height: 6),
            Text(
              'Awaiting clearance · Not yet counted toward paid balance.',
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else if (payment.isReversed) ...[
            const SizedBox(height: 6),
            Text(
              'This payment was reversed and is void.',
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (payment.hasReceipt || payment.reference != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: palette.divider),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    payment.hasReceipt
                        ? 'Receipt ${payment.receiptNumber}'
                        : 'Ref: ${payment.reference}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (payment.hasReceipt && onDownloadReceipt != null)
                  TextButton.icon(
                    onPressed: downloadDisabled ? null : onDownloadReceipt,
                    icon: isDownloading
                        ? const SizedBox.square(
                            dimension: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_outlined, size: 17),
                    label: Text(isDownloading ? 'Opening…' : 'Receipt'),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.textMuted,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
