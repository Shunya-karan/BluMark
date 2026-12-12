import 'package:flutter/material.dart';

import '../../../../core/theme/student_theme.dart';
import '../utils/fee_formatters.dart';

class FeeStatusBadge extends StatelessWidget {
  const FeeStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final String status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final upper = status.toUpperCase();
    final (Color bg, Color fg, IconData icon) = switch (upper) {
      'PAID' || 'CONFIRMED' => (
        palette.green,
        palette.success,
        Icons.check_circle_outline_rounded,
      ),
      'OVERDUE' || 'REVERSED' => (
        palette.rose,
        palette.error,
        upper == 'REVERSED'
            ? Icons.cancel_outlined
            : Icons.warning_amber_rounded,
      ),
      'PARTIALLY_PAID' || 'PENDING_CLEARANCE' => (
        palette.amber,
        palette.warning,
        Icons.schedule_rounded,
      ),
      'UPCOMING' => (
        palette.lightBlue,
        palette.info,
        Icons.event_outlined,
      ),
      _ => (
        palette.field,
        palette.textSecondary,
        Icons.receipt_long_outlined,
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 13 : 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              feeStatusLabel(upper),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StudentTypography.secondaryInfo.copyWith(
                color: fg,
                fontSize: compact ? 11.5 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
