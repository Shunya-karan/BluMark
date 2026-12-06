import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import 'attendance_record_card.dart';

class AttendanceHistoryList extends StatelessWidget {
  const AttendanceHistoryList({
    super.key,
    required this.records,
    this.hasActiveFilters = false,
    this.onClearFilters,
  });

  final List<Map<String, dynamic>> records;
  final bool hasActiveFilters;
  final VoidCallback? onClearFilters;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    if (records.isEmpty) {
      return StudentEmptyCard(
        icon: hasActiveFilters
            ? Icons.filter_alt_off_outlined
            : Icons.fact_check_outlined,
        title: hasActiveFilters
            ? 'No matching records'
            : 'No attendance records found',
        message: hasActiveFilters
            ? 'Try adjusting or clearing your active filters.'
            : 'Completed attendance sessions will appear here.',
        actionLabel: hasActiveFilters ? 'Clear filters' : null,
        onAction: onClearFilters,
      );
    }

    final groups = <String, List<Map<String, dynamic>>>{};
    for (final record in records) {
      final label = studentDateGroupLabel(record['date'] ?? record['startTime']);
      groups.putIfAbsent(label, () => []).add(record);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6, left: 2),
            child: Row(
              children: [
                Text(
                  group.key,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '· ${group.value.length} ${group.value.length == 1 ? 'session' : 'sessions'}',
                  style: StudentTypography.secondaryInfo.copyWith(
                    fontSize: 11.5,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
          StudentSurfaceCard(
            padding: EdgeInsets.zero,
            radius: 16,
            child: Column(
              children: [
                for (var i = 0; i < group.value.length; i++) ...[
                  AttendanceRecordCard(record: group.value[i]),
                  if (i < group.value.length - 1) const Divider(height: 1),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}
