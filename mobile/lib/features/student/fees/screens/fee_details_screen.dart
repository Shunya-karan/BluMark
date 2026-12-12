import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_assignment.dart';
import '../providers/fee_providers.dart';
import '../utils/fee_formatters.dart';
import '../widgets/fee_balance_card.dart';
import '../widgets/fee_breakdown_card.dart';
import '../widgets/fee_status_badge.dart';
import '../widgets/payment_history_card.dart';

class FeeDetailsScreen extends ConsumerStatefulWidget {
  const FeeDetailsScreen({super.key, required this.assignmentId});

  final String assignmentId;

  @override
  ConsumerState<FeeDetailsScreen> createState() => _FeeDetailsScreenState();
}

class _FeeDetailsScreenState extends ConsumerState<FeeDetailsScreen> {
  String? _downloadingPaymentId;

  Future<void> _downloadReceipt(String paymentId) async {
    if (_downloadingPaymentId != null) return;
    await downloadAndOpenFeeReceipt(
      context: context,
      ref: ref,
      paymentId: paymentId,
      onStart: () => setState(() => _downloadingPaymentId = paymentId),
      onFinish: () {
        if (mounted) setState(() => _downloadingPaymentId = null);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final detailAsync = ref.watch(
      feeAssignmentDetailProvider(widget.assignmentId),
    );

    return RefreshIndicator(
      color: palette.teal,
      backgroundColor: palette.surface,
      onRefresh: () async =>
          ref.invalidate(feeAssignmentDetailProvider(widget.assignmentId)),
      child: StudentPage(
        title: 'Fee details',
        showBack: true,
        actions: [
          IconButton(
            onPressed: () =>
                ref.invalidate(feeAssignmentDetailProvider(widget.assignmentId)),
            tooltip: 'Refresh fee details',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        child: detailAsync.when(
          loading: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentSkeletonBox(height: 100, radius: 16),
              SizedBox(height: 12),
              StudentSkeletonBox(height: 140, radius: 16),
              SizedBox(height: 12),
              StudentSkeletonBox(height: 180, radius: 16),
            ],
          ),
          error: (error, _) => StudentEmptyCard(
            icon: Icons.cloud_off_outlined,
            title: 'Fee details unavailable',
            message: studentFriendlyError(
              error,
              'Try again or contact your institution’s accounts office.',
            ),
            actionLabel: 'Retry',
            onAction: () =>
                ref.invalidate(feeAssignmentDetailProvider(widget.assignmentId)),
          ),
          data: (detail) => _DetailsContent(
            detail: detail,
            downloadingPaymentId: _downloadingPaymentId,
            onDownloadReceipt: _downloadReceipt,
          ),
        ),
      ),
    );
  }
}

class _DetailsContent extends StatelessWidget {
  const _DetailsContent({
    required this.detail,
    required this.downloadingPaymentId,
    required this.onDownloadReceipt,
  });

  final FeeAssignmentDetail detail;
  final String? downloadingPaymentId;
  final ValueChanged<String> onDownloadReceipt;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final currency = detail.currency;
    final paidInstallments = detail.installments
        .where((item) => item.isPaid)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudentSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                detail.name,
                style: StudentTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (detail.academicYear.isNotEmpty) detail.academicYear,
                  if (detail.className.isNotEmpty)
                    studentDisplayName(detail.className),
                  if (detail.institutionName.isNotEmpty)
                    studentDisplayName(detail.institutionName),
                ].join(' · '),
                style: StudentTypography.secondaryInfo.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              if (detail.assignedAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Assigned ${studentDate(detail.assignedAt)}',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        FeeAssignmentSummaryBanner(
          payableMinor: detail.payableMinor,
          paidMinor: detail.paidMinor,
          outstandingMinor: detail.outstandingMinor,
          overdueMinor: detail.overdueMinor,
          currency: currency,
          status: detail.status,
        ),
        const SizedBox(height: 12),
        StudentSurfaceCard(
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              _SummaryStat(
                label: 'Original',
                value: formatInrMinor(detail.originalMinor, currency: currency),
              ),
              _SummaryStat(
                label: 'Concessions',
                value: formatInrMinor(
                  detail.concessionsMinor,
                  currency: currency,
                ),
                color: detail.concessionsMinor > 0 ? palette.success : null,
              ),
              _SummaryStat(
                label: 'Additional charges',
                value: formatInrMinor(detail.chargesMinor, currency: currency),
                color: detail.chargesMinor > 0 ? palette.warning : null,
              ),
              _SummaryStat(
                label: 'Net payable',
                value: formatInrMinor(detail.payableMinor, currency: currency),
              ),
              _SummaryStat(
                label: 'Paid',
                value: formatInrMinor(detail.paidMinor, currency: currency),
                color: palette.success,
              ),
              _SummaryStat(
                label: 'Overdue',
                value: formatInrMinor(detail.overdueMinor, currency: currency),
                color: detail.overdueMinor > 0 ? palette.error : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const StudentSectionTitle(title: 'Fee breakdown'),
        FeeBreakdownCard(detail: detail),
        const SizedBox(height: 18),
        const StudentSectionTitle(title: 'Concessions & adjustments'),
        FeeAdjustmentsCard(detail: detail),
        const SizedBox(height: 18),
        StudentSectionTitle(
          title: 'Installments (${detail.installments.length})',
          action: detail.id.isEmpty ? null : 'Full schedule',
          onTap: detail.id.isEmpty
              ? null
              : () => context.push('/student/fees/${detail.id}/installments'),
        ),
        if (detail.installments.isEmpty)
          const StudentEmptyCard(
            icon: Icons.event_note_outlined,
            title: 'No installments scheduled',
            message: 'Installment milestones will appear here when published.',
          )
        else ...[
          StudentSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$paidInstallments of ${detail.installments.length} installments fully paid',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < detail.installments.length; i++) ...[
                  if (i > 0) Divider(height: 16, color: palette.divider),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            detail.installments[i].label,
                            style: StudentTypography.body.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          FeeStatusBadge(
                            status: detail.installments[i].status,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              'Due ${formatFeeCalendarDate(detail.installments[i].dueOn)} · Paid ${formatInrMinor(detail.installments[i].paidMinor, currency: currency)} of ${formatInrMinor(detail.installments[i].payableMinor, currency: currency)}',
                              style: StudentTypography.secondaryInfo.copyWith(
                                color: detail.installments[i].isOverdue
                                    ? palette.error
                                    : palette.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatInrMinor(
                              detail.installments[i].outstandingMinor,
                              currency: currency,
                            ),
                            style: StudentTypography.body.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
                if (detail.id.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push(
                      '/student/fees/${detail.id}/installments',
                    ),
                    icon: const Icon(Icons.timeline_rounded, size: 18),
                    label: const Text('Open installment timeline'),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        StudentSectionTitle(
          title: 'Payment history (${detail.payments.length})',
          action: 'All payments',
          onTap: () => context.push('/student/fees/payments'),
        ),
        if (detail.payments.isEmpty)
          const StudentEmptyCard(
            icon: Icons.payments_outlined,
            title: 'No payments recorded',
            message:
                'Recorded payments and receipts for this assignment will appear here.',
          )
        else
          for (final payment in detail.payments)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PaymentHistoryCard(
                payment: payment,
                isDownloading: downloadingPaymentId == payment.id,
                downloadDisabled: downloadingPaymentId != null,
                onTap: payment.id.isEmpty
                    ? () {}
                    : () => context.push('/student/fees/payments/${payment.id}'),
                onDownloadReceipt: payment.hasReceipt && payment.id.isNotEmpty
                    ? () => onDownloadReceipt(payment.id)
                    : null,
              ),
            ),
        const SizedBox(height: 8),
        Text(
          'If a payment is missing, contact your institution’s accounts office.',
          style: StudentTypography.secondaryInfo.copyWith(
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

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
            color: color ?? palette.textPrimary,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
