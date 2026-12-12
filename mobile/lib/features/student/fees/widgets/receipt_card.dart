import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_payment.dart';
import '../utils/fee_formatters.dart';
import 'fee_status_badge.dart';

class ReceiptCard extends StatelessWidget {
  const ReceiptCard({
    super.key,
    required this.receipt,
    required this.onDownload,
    this.isDownloading = false,
    this.downloadDisabled = false,
  });

  final FeeReceiptItem receipt;
  final VoidCallback onDownload;
  final bool isDownloading;
  final bool downloadDisabled;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return StudentSurfaceCard(
      borderColor: receipt.isReversed
          ? palette.error.withValues(alpha: 0.4)
          : null,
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
                  color: receipt.isReversed ? palette.rose : palette.lightTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.picture_as_pdf_outlined,
                  color: receipt.isReversed ? palette.error : palette.teal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      receipt.receiptNumber,
                      style: StudentTypography.cardTitle.copyWith(
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${receipt.structureName}${receipt.academicYear.isEmpty ? '' : ' · ${receipt.academicYear}'}',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FeeStatusBadge(
                status: receipt.isReversed ? 'REVERSED' : 'CONFIRMED',
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Amount',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  Text(
                    formatInrMinor(
                      receipt.amountMinor,
                      currency: receipt.currency,
                    ),
                    style: StudentTypography.cardTitle.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      decoration: receipt.isReversed
                          ? TextDecoration.lineThrough
                          : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payment date',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  Text(
                    '${formatFeeCalendarDate(receipt.paidOn)} · ${paymentMethodLabel(receipt.method)}',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (receipt.isReversed) ...[
            const SizedBox(height: 8),
            Text(
              'Marked void — original payment was reversed.',
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: downloadDisabled ? null : onDownload,
              icon: isDownloading
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_rounded, size: 18),
              label: Text(
                isDownloading
                    ? 'Downloading PDF…'
                    : receipt.isReversed
                    ? 'Download void receipt PDF'
                    : 'Download receipt PDF',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
