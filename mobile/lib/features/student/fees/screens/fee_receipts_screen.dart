import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../providers/fee_providers.dart';
import '../utils/fee_formatters.dart';
import '../widgets/receipt_card.dart';

class FeeReceiptsScreen extends ConsumerStatefulWidget {
  const FeeReceiptsScreen({super.key});

  @override
  ConsumerState<FeeReceiptsScreen> createState() => _FeeReceiptsScreenState();
}

class _FeeReceiptsScreenState extends ConsumerState<FeeReceiptsScreen> {
  int _page = 1;
  String? _downloadingReceiptId;

  Future<void> _downloadReceipt(String id) async {
    if (_downloadingReceiptId != null) return;
    await downloadAndOpenFeeReceipt(
      context: context,
      ref: ref,
      paymentId: id,
      onStart: () => setState(() => _downloadingReceiptId = id),
      onFinish: () {
        if (mounted) setState(() => _downloadingReceiptId = null);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final receiptsAsync = ref.watch(feeReceiptsProvider(_page));

    return RefreshIndicator(
      color: palette.teal,
      backgroundColor: palette.surface,
      onRefresh: () async => ref.invalidate(feeReceiptsProvider(_page)),
      child: StudentPage(
        title: 'Fee receipts',
        showBack: true,
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(feeReceiptsProvider(_page)),
            tooltip: 'Refresh receipts',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        child: receiptsAsync.when(
          loading: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentSkeletonBox(height: 150, radius: 16),
              SizedBox(height: 10),
              StudentSkeletonBox(height: 150, radius: 16),
            ],
          ),
          error: (error, _) => StudentEmptyCard(
            icon: Icons.cloud_off_outlined,
            title: 'Receipts unavailable',
            message: studentFriendlyError(error),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(feeReceiptsProvider(_page)),
          ),
          data: (data) {
            if (data.receipts.isEmpty) {
              return const StudentEmptyCard(
                icon: Icons.picture_as_pdf_outlined,
                title: 'No receipts issued yet',
                message:
                    'Official PDF receipts appear here once payments are confirmed.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final receipt in data.receipts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ReceiptCard(
                      receipt: receipt,
                      isDownloading: _downloadingReceiptId == receipt.id,
                      downloadDisabled: _downloadingReceiptId != null,
                      onDownload: () => _downloadReceipt(receipt.id),
                    ),
                  ),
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
      ),
    );
  }
}
