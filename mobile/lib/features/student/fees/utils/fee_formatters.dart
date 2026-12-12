import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/secure_storage_service.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';

String formatInrMinor(int minor, {String currency = 'INR'}) {
  final negative = minor < 0;
  final absValue = minor.abs();
  final whole = (absValue ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(?:\d{2})*\d{3}$)'),
    (_) => ',',
  );
  final fraction = (absValue % 100).toString().padLeft(2, '0');
  final prefix = currency == 'INR' ? '₹' : '$currency ';
  return '${negative ? '-' : ''}$prefix$whole.$fraction';
}

const _feeMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _feeFullMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Formats pure calendar dates (like `dueOn` or `paidOn` stored as UTC midnight)
/// without shifting days across local device timezones.
String formatFeeCalendarDate(DateTime? date) {
  if (date == null) return '—';
  final utc = date.toUtc();
  final dd = utc.day.toString().padLeft(2, '0');
  return '$dd ${_feeMonths[utc.month - 1]} ${utc.year}';
}

String formatFeeMonthYear(DateTime? date) {
  if (date == null) return 'Other';
  final utc = date.toUtc();
  return '${_feeFullMonths[utc.month - 1]} ${utc.year}';
}

String dueDateDeltaLabel(DateTime? dueOn) {
  if (dueOn == null) return '';
  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final target = DateTime.utc(dueOn.toUtc().year, dueOn.toUtc().month, dueOn.toUtc().day);
  final days = target.difference(today).inDays;
  if (days < 0) {
    final overdueDays = days.abs();
    return overdueDays == 1
        ? 'Overdue by 1 day'
        : 'Overdue by $overdueDays days';
  }
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  return 'Due in $days days';
}

String feeStatusLabel(String status) => switch (status.toUpperCase()) {
  'PAID' => 'Paid',
  'PARTIALLY_PAID' => 'Partially paid',
  'UNPAID' => 'Unpaid',
  'OVERDUE' => 'Overdue',
  'UPCOMING' => 'Upcoming',
  'NO_FEES' => 'No fees',
  'CONFIRMED' => 'Confirmed',
  'PENDING_CLEARANCE' => 'Pending clearance',
  'REVERSED' => 'Reversed',
  _ => studentDisplayName(status.replaceAll('_', ' ')),
};

String adjustmentKindLabel(String kind) => switch (kind.toUpperCase()) {
  'SCHOLARSHIP' => 'Scholarship',
  'DISCOUNT' => 'Discount',
  'CONCESSION' => 'Concession',
  'WAIVER' => 'Waiver',
  'CHARGE' => 'Additional charge',
  _ => studentDisplayName(kind.replaceAll('_', ' ')),
};

String paymentMethodLabel(String method) => switch (method.toUpperCase()) {
  'CASH' => 'Cash',
  'UPI' => 'UPI',
  'BANK_TRANSFER' => 'Bank transfer',
  'CHEQUE' => 'Cheque',
  'DEMAND_DRAFT' => 'Demand draft',
  'OTHER' => 'Other',
  _ => studentDisplayName(method.replaceAll('_', ' ')),
};

IconData paymentMethodIcon(String method) => switch (method.toUpperCase()) {
  'CASH' => Icons.payments_outlined,
  'UPI' => Icons.qr_code_2_rounded,
  'BANK_TRANSFER' => Icons.account_balance_outlined,
  'CHEQUE' => Icons.request_quote_outlined,
  'DEMAND_DRAFT' => Icons.description_outlined,
  _ => Icons.receipt_long_outlined,
};

const _receiptChannel = MethodChannel('blumark/attendance_reports');

Future<void> downloadAndOpenFeeReceipt({
  required BuildContext context,
  required WidgetRef ref,
  required String paymentId,
  required VoidCallback onStart,
  required VoidCallback onFinish,
}) async {
  final generation = SecureStorageService.sessionGeneration;
  onStart();
  try {
    final bytes = await ref
        .read(studentRepositoryProvider)
        .downloadFeeReceipt(paymentId);
    if (!context.mounted || generation != SecureStorageService.sessionGeneration) {
      return;
    }
    final file = await _receiptChannel.invokeMethod<String>('save', {
      'bytes': bytes,
      'format': 'pdf',
    });
    if (!context.mounted ||
        generation != SecureStorageService.sessionGeneration ||
        file == null) {
      return;
    }
    await _receiptChannel.invokeMethod<void>('open', {
      'id': file,
      'feeReceipt': true,
    });
  } catch (_) {
    if (context.mounted && generation == SecureStorageService.sessionGeneration) {
      showStudentSnackBar(
        context,
        message: 'Unable to open the receipt. Please try again.',
        isError: true,
      );
    }
  } finally {
    if (context.mounted) onFinish();
  }
}
