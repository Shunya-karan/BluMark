import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_payment.dart';
import '../providers/fee_providers.dart';
import '../utils/fee_formatters.dart';
import '../widgets/fee_status_badge.dart';

class FeePaymentDetailsScreen extends ConsumerStatefulWidget {
  const FeePaymentDetailsScreen({super.key, required this.paymentId});

  final String paymentId;

  @override
  ConsumerState<FeePaymentDetailsScreen> createState() =>
      _FeePaymentDetailsScreenState();
}

class _FeePaymentDetailsScreenState
    extends ConsumerState<FeePaymentDetailsScreen> {
  bool _downloading = false;

  Future<void> _downloadReceipt(String id) async {
    if (_downloading) return;
    await downloadAndOpenFeeReceipt(
      context: context,
      ref: ref,
      paymentId: id,
      onStart: () => setState(() => _downloading = true),
      onFinish: () {
        if (mounted) setState(() => _downloading = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final paymentAsync = ref.watch(feePaymentDetailProvider(widget.paymentId));

    return RefreshIndicator(
      color: palette.teal,
      backgroundColor: palette.surface,
      onRefresh: () async =>
          ref.invalidate(feePaymentDetailProvider(widget.paymentId)),
      child: StudentPage(
        title: 'Payment details',
        showBack: true,
        child: paymentAsync.when(
          loading: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentSkeletonBox(height: 140, radius: 16),
              SizedBox(height: 12),
              StudentSkeletonBox(height: 180, radius: 16),
            ],
          ),
          error: (error, _) => StudentEmptyCard(
            icon: Icons.cloud_off_outlined,
            title: 'Payment details unavailable',
            message: studentFriendlyError(error),
            actionLabel: 'Retry',
            onAction: () =>
                ref.invalidate(feePaymentDetailProvider(widget.paymentId)),
          ),
          data: (payment) => _PaymentDetailsBody(
            payment: payment,
            downloading: _downloading,
            onDownload: () => _downloadReceipt(payment.id),
          ),
        ),
      ),
    );
  }
}

class _PaymentDetailsBody extends StatelessWidget {
  const _PaymentDetailsBody({
    required this.payment,
    required this.downloading,
    required this.onDownload,
  });

  final FeePaymentItem payment;
  final bool downloading;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudentSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Amount paid',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  FeeStatusBadge(status: payment.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                formatInrMinor(payment.amountMinor, currency: payment.currency),
                style: StudentTypography.numericMetric.copyWith(
                  color: palette.textPrimary,
                  decoration: payment.isReversed
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${payment.structureName}${payment.academicYear.isEmpty ? '' : ' · ${payment.academicYear}'}',
                style: StudentTypography.secondaryInfo.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (payment.isPending) ...[
          const SizedBox(height: 12),
          StudentSurfaceCard(
            color: palette.amber,
            borderColor: palette.warning.withValues(alpha: 0.45),
            elevated: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.schedule_rounded, color: palette.warning, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This cheque payment is awaiting clearance and is not counted toward your paid balance until confirmed.',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else if (payment.isReversed) ...[
          const SizedBox(height: 12),
          StudentSurfaceCard(
            color: palette.rose,
            borderColor: palette.error.withValues(alpha: 0.45),
            elevated: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.cancel_outlined, color: palette.error, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This payment has been reversed and marked void.${payment.reversedAt != null ? ' Reversed on ${studentDate(payment.reversedAt)}.' : ''}',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        StudentSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Transaction information',
                style: StudentTypography.cardTitle.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Payment date',
                value: formatFeeCalendarDate(payment.paidOn),
              ),
              _DetailRow(
                label: 'Method',
                value: paymentMethodLabel(payment.method),
              ),
              if (payment.reference != null && payment.reference!.isNotEmpty)
                _DetailRow(
                  label: 'Transaction reference',
                  value: payment.reference!,
                ),
              if (payment.hasReceipt)
                _DetailRow(
                  label: 'Receipt number',
                  value: payment.receiptNumber!,
                ),
              if (payment.className.isNotEmpty)
                _DetailRow(
                  label: 'Class',
                  value: studentDisplayName(payment.className),
                ),
              if (payment.institutionName.isNotEmpty)
                _DetailRow(
                  label: 'Institution',
                  value: studentDisplayName(payment.institutionName),
                ),
              if (payment.remarks != null && payment.remarks!.isNotEmpty)
                _DetailRow(label: 'Remarks', value: payment.remarks!),
            ],
          ),
        ),
        if (payment.allocations.isNotEmpty) ...[
          const SizedBox(height: 12),
          StudentSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Applied to installments',
                  style: StudentTypography.cardTitle.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < payment.allocations.length; i++) ...[
                  if (i > 0) Divider(height: 16, color: palette.divider),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              payment.allocations[i].label,
                              style: StudentTypography.body.copyWith(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (payment.allocations[i].dueOn != null)
                              Text(
                                'Due ${formatFeeCalendarDate(payment.allocations[i].dueOn)}',
                                style: StudentTypography.secondaryInfo.copyWith(
                                  color: palette.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        formatInrMinor(
                          payment.allocations[i].amountMinor,
                          currency: payment.currency,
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
              ],
            ),
          ),
        ],
        if (payment.hasReceipt) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: downloading ? null : onDownload,
            icon: downloading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(
              downloading
                  ? 'Downloading receipt PDF…'
                  : payment.isReversed
                  ? 'Download void receipt PDF'
                  : 'Download / open receipt PDF',
            ),
          ),
        ],
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: StudentTypography.body.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
