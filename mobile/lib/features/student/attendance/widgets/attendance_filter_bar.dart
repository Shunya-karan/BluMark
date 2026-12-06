import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';

class AttendanceFilterBar extends ConsumerWidget {
  const AttendanceFilterBar({super.key, required this.subjects});

  final List<Map<String, dynamic>> subjects;

  static int activeCount(WidgetRef ref) {
    var count = 0;
    if (ref.watch(attendanceStatusFilterProvider) != null) count++;
    if (ref.watch(attendanceSubjectFilterProvider) != null) count++;
    if (ref.watch(attendanceFromFilterProvider) != null ||
        ref.watch(attendanceToFilterProvider) != null) {
      count++;
    }
    return count;
  }

  static void clearAll(WidgetRef ref) {
    ref.read(attendanceStatusFilterProvider.notifier).state = null;
    ref.read(attendanceSubjectFilterProvider.notifier).state = null;
    ref.read(attendanceFromFilterProvider.notifier).state = null;
    ref.read(attendanceToFilterProvider.notifier).state = null;
  }

  static Future<void> openSheet(
    BuildContext context,
    List<Map<String, dynamic>> subjects,
  ) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _AdvancedFilterSheet(subjects: subjects),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final status = ref.watch(attendanceStatusFilterProvider);
    final subjectId = ref.watch(attendanceSubjectFilterProvider);
    final from = ref.watch(attendanceFromFilterProvider);
    final to = ref.watch(attendanceToFilterProvider);

    final activeFilters = activeCount(ref);
    final selectedSubjectName = subjects
        .where((s) => studentString(s['subjectId']) == subjectId)
        .map((s) => studentDisplayName(studentString(s['subjectName'])))
        .firstOrNull;

    final statusLabel = switch (status) {
      'PRESENT' => 'Present',
      'ABSENT' => 'Absent',
      'LATE' => 'Late',
      'EXCUSED' => 'Excused',
      _ => 'Status',
    };

    final dateLabel = from != null && to != null
        ? '${studentShortDate(from)} – ${studentShortDate(to)}'
        : 'Date range';

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterPill(
            icon: Icons.tune_rounded,
            label: activeFilters > 0 ? 'Filters ($activeFilters)' : 'Filters',
            selected: activeFilters > 0,
            onTap: () => openSheet(context, subjects),
          ),
          const SizedBox(width: 8),
          _FilterPill(
            icon: Icons.check_circle_outline_rounded,
            label: statusLabel,
            selected: status != null,
            showDropdown: true,
            onTap: () => openSheet(context, subjects),
          ),
          if (subjects.isNotEmpty) ...[
            const SizedBox(width: 8),
            _FilterPill(
              icon: Icons.menu_book_outlined,
              label: selectedSubjectName ?? 'Subject',
              selected: subjectId != null,
              showDropdown: true,
              onTap: () => openSheet(context, subjects),
            ),
          ],
          const SizedBox(width: 8),
          _FilterPill(
            icon: Icons.date_range_outlined,
            label: dateLabel,
            selected: from != null && to != null,
            onTap: () => _pickDateRange(context, ref, from, to),
          ),
          if (activeFilters > 0) ...[
            const SizedBox(width: 8),
            ActionChip(
              avatar: Icon(Icons.close_rounded, size: 16, color: palette.error),
              label: Text(
                'Clear',
                style: StudentTypography.secondaryInfo.copyWith(
                  color: palette.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              backgroundColor: palette.rose,
              side: BorderSide(color: palette.error.withValues(alpha: 0.25)),
              onPressed: () => clearAll(ref),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _pickDateRange(
    BuildContext context,
    WidgetRef ref,
    DateTime? from,
    DateTime? to,
  ) async {
    final today = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year, today.month, today.day, 23, 59, 59, 999),
      initialDateRange: from == null || to == null
          ? null
          : DateTimeRange(start: from, end: to),
    );
    if (range == null) return;
    ref.read(attendanceFromFilterProvider.notifier).state = range.start;
    ref.read(attendanceToFilterProvider.notifier).state = DateTime(
      range.end.year,
      range.end.month,
      range.end.day,
      23,
      59,
      59,
      999,
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.showDropdown = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool showDropdown;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Material(
      color: selected ? palette.active : palette.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? palette.teal : palette.border,
              width: selected ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? palette.primary : palette.textSecondary,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: selected ? palette.primary : palette.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (showDropdown) ...[
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: selected ? palette.primary : palette.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AdvancedFilterSheet extends ConsumerWidget {
  const _AdvancedFilterSheet({required this.subjects});

  final List<Map<String, dynamic>> subjects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final status = ref.watch(attendanceStatusFilterProvider);
    final subjectId = ref.watch(attendanceSubjectFilterProvider);
    final from = ref.watch(attendanceFromFilterProvider);
    final to = ref.watch(attendanceToFilterProvider);
    final hasAny =
        status != null || subjectId != null || from != null || to != null;

    const statuses = <(String?, String)>[
      (null, 'All'),
      ('PRESENT', 'Present'),
      ('LATE', 'Late'),
      ('EXCUSED', 'Excused'),
      ('ABSENT', 'Absent'),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filter attendance',
                  style: StudentTypography.sectionHeading.copyWith(
                    fontSize: 20,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (hasAny)
                TextButton(
                  onPressed: () => AttendanceFilterBar.clearAll(ref),
                  child: const Text('Reset all'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Status',
            style: StudentTypography.cardTitle.copyWith(
              fontSize: 14,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (value, label) in statuses)
                ChoiceChip(
                  label: Text(label),
                  selected: status == value,
                  onSelected: (_) =>
                      ref.read(attendanceStatusFilterProvider.notifier).state =
                          value,
                ),
            ],
          ),
          if (subjects.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Subject',
              style: StudentTypography.cardTitle.copyWith(
                fontSize: 14,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All subjects'),
                  selected: subjectId == null,
                  onSelected: (_) =>
                      ref.read(attendanceSubjectFilterProvider.notifier).state =
                          null,
                ),
                for (final item in subjects)
                  ChoiceChip(
                    label: Text(
                      studentDisplayName(studentString(item['subjectName'])),
                    ),
                    selected: subjectId == studentString(item['subjectId']),
                    onSelected: (_) =>
                        ref
                            .read(attendanceSubjectFilterProvider.notifier)
                            .state = studentString(
                          item['subjectId'],
                        ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Date range',
            style: StudentTypography.cardTitle.copyWith(
              fontSize: 14,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      AttendanceFilterBar._pickDateRange(context, ref, from, to),
                  icon: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(
                    from == null || to == null
                        ? 'Select date range'
                        : '${studentDate(from)} – ${studentDate(to)}',
                  ),
                ),
              ),
              if (from != null && to != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Clear date range',
                  onPressed: () {
                    ref.read(attendanceFromFilterProvider.notifier).state =
                        null;
                    ref.read(attendanceToFilterProvider.notifier).state = null;
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ],
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}
