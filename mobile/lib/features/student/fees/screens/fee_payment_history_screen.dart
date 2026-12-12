import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_payment.dart';
import '../providers/fee_providers.dart';
import '../utils/fee_formatters.dart';
import '../widgets/payment_history_card.dart';

class FeePaymentHistoryScreen extends ConsumerStatefulWidget {
  const FeePaymentHistoryScreen({super.key});

  @override
  ConsumerState<FeePaymentHistoryScreen> createState() =>
      _FeePaymentHistoryScreenState();
}

class _FeePaymentHistoryScreenState
    extends ConsumerState<FeePaymentHistoryScreen> {
  int _page = 1;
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
    final selectedStatus = ref.watch(feePaymentStatusFilterProvider);
    final paymentsAsync = ref.watch(feePaymentsProvider(_page));

    return RefreshIndicator(
      color: palette.teal,
      backgroundColor: palette.surface,
      onRefresh: () async => ref.invalidate(feePaymentsProvider(_page)),
      child: StudentPage(
        title: 'Payment history',
        showBack: true,
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(feePaymentsProvider(_page)),
            tooltip: 'Refresh payments',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    (null, 'All'),
                    ('CONFIRMED', 'Confirmed'),
                    ('PENDING_CLEARANCE', 'Pending clearance'),
                    ('REVERSED', 'Reversed'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: selectedStatus == entry.$1,
                      onSelected: (_) {
                        ref
                            .read(feePaymentStatusFilterProvider.notifier)
                            .state = entry.$1;
                        setState(() => _page = 1);
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            paymentsAsync.when(
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StudentSkeletonBox(height: 112, radius: 16),
                  SizedBox(height: 10),
                  StudentSkeletonBox(height: 112, radius: 16),
                  SizedBox(height: 10),
                  StudentSkeletonBox(height: 112, radius: 16),
                ],
              ),
              error: (error, _) => StudentEmptyCard(
                icon: Icons.cloud_off_outlined,
                title: 'Payment history unavailable',
                message: studentFriendlyError(error),
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(feePaymentsProvider(_page)),
              ),
              data: (data) {
                if (data.payments.isEmpty) {
                  return StudentEmptyCard(
                    icon: Icons.payments_outlined,
                    title: selectedStatus == null
                        ? 'No payments recorded'
                        : 'No matching payments',
                    message: selectedStatus == null
                        ? 'Confirmed, pending cheque, and reversed fee payments will appear here.'
                        : 'No payments match the selected status filter.',
                    actionLabel: selectedStatus != null ? 'Show all' : null,
                    onAction: selectedStatus != null
                        ? () {
                            ref
                                .read(feePaymentStatusFilterProvider.notifier)
                                .state = null;
                            setState(() => _page = 1);
                          }
                        : null,
                  );
                }

                final grouped = <String, List<FeePaymentItem>>{};
                for (final item in data.payments) {
                  final month = formatFeeMonthYear(item.paidOn);
                  grouped.putIfAbsent(month, () => []).add(item);
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final group in grouped.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 8),
                        child: Text(
                          group.key,
                          style: StudentTypography.secondaryInfo.copyWith(
                            color: palette.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      for (final payment in group.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PaymentHistoryCard(
                            payment: payment,
                            isDownloading: _downloadingPaymentId == payment.id,
                            downloadDisabled: _downloadingPaymentId != null,
                            onTap: () => context.push(
                              '/student/fees/payments/${payment.id}',
                            ),
                            onDownloadReceipt: payment.hasReceipt
                                ? () => _downloadReceipt(payment.id)
                                : null,
                          ),
                        ),
                    ],
                    if (_page > 1 || data.hasMore)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_page > 1)
                            OutlinedButton(
                              onPressed: () => setState(() => _page--),
                              child: const Text('Previous'),
                            )
                          else
                            const SizedBox.shrink(),
                          if (data.hasMore)
                            OutlinedButton(
                              onPressed: () => setState(() => _page++),
                              child: const Text('Next'),
                            ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
