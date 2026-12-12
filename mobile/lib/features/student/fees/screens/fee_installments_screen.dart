import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_assignment.dart';
import '../models/fee_installment.dart';
import '../providers/fee_providers.dart';
import '../widgets/fee_balance_card.dart';
import '../widgets/installment_timeline.dart';

class FeeInstallmentsScreen extends ConsumerStatefulWidget {
  const FeeInstallmentsScreen({super.key, this.assignmentId});

  final String? assignmentId;

  @override
  ConsumerState<FeeInstallmentsScreen> createState() =>
      _FeeInstallmentsScreenState();
}

class _FeeInstallmentsScreenState extends ConsumerState<FeeInstallmentsScreen> {
  String _filter = 'ALL';
  String? _selectedAssignmentId;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final explicitId = widget.assignmentId;

    if (explicitId != null && explicitId.isNotEmpty) {
      return _buildForAssignment(context, palette, explicitId, const []);
    }

    final overviewAsync = ref.watch(feeOverviewProvider);
    return overviewAsync.when(
      loading: () => StudentPage(
        title: 'Installment schedule',
        showBack: true,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudentSkeletonBox(height: 110, radius: 16),
            SizedBox(height: 12),
            StudentSkeletonBox(height: 140, radius: 16),
          ],
        ),
      ),
      error: (error, _) => StudentPage(
        title: 'Installment schedule',
        showBack: true,
        child: StudentEmptyCard(
          icon: Icons.cloud_off_outlined,
          title: 'Schedule unavailable',
          message: studentFriendlyError(error),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(feeOverviewProvider),
        ),
      ),
      data: (overview) {
        if (overview.assignments.isEmpty) {
          return StudentPage(
            title: 'Installment schedule',
            showBack: true,
            child: const StudentEmptyCard(
              icon: Icons.event_note_outlined,
              title: 'No installments yet',
              message: 'Your installment schedule will appear after fees are assigned.',
            ),
          );
        }
        final activeId = overview.assignments.any(
              (item) => item.id == _selectedAssignmentId,
            )
            ? _selectedAssignmentId!
            : overview.assignments.first.id;
        return _buildForAssignment(
          context,
          palette,
          activeId,
          overview.assignments,
        );
      },
    );
  }

  Widget _buildForAssignment(
    BuildContext context,
    StudentPalette palette,
    String targetId,
    List<FeeAssignmentSummary> choices,
  ) {
    final detailAsync = ref.watch(feeAssignmentDetailProvider(targetId));

    return RefreshIndicator(
      color: palette.teal,
      backgroundColor: palette.surface,
      onRefresh: () async =>
          ref.invalidate(feeAssignmentDetailProvider(targetId)),
      child: StudentPage(
        title: 'Installment schedule',
        showBack: true,
        actions: [
          IconButton(
            onPressed: () =>
                ref.invalidate(feeAssignmentDetailProvider(targetId)),
            tooltip: 'Refresh installments',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (choices.length > 1) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final choice in choices) ...[
                      ChoiceChip(
                        label: Text(choice.name),
                        selected: choice.id == targetId,
                        onSelected: (_) =>
                            setState(() => _selectedAssignmentId = choice.id),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            detailAsync.when(
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StudentSkeletonBox(height: 120, radius: 16),
                  SizedBox(height: 12),
                  StudentSkeletonBox(height: 110, radius: 16),
                  SizedBox(height: 12),
                  StudentSkeletonBox(height: 110, radius: 16),
                ],
              ),
              error: (error, _) => StudentEmptyCard(
                icon: Icons.cloud_off_outlined,
                title: 'Unable to load installments',
                message: studentFriendlyError(error),
                actionLabel: 'Retry',
                onAction: () =>
                    ref.invalidate(feeAssignmentDetailProvider(targetId)),
              ),
              data: (detail) {
                final filtered = _applyFilter(detail.installments);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FeeAssignmentSummaryBanner(
                      payableMinor: detail.payableMinor,
                      paidMinor: detail.paidMinor,
                      outstandingMinor: detail.outstandingMinor,
                      overdueMinor: detail.overdueMinor,
                      currency: detail.currency,
                      status: detail.status,
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final entry in const [
                            ('ALL', 'All'),
                            ('OVERDUE', 'Overdue'),
                            ('UPCOMING', 'Upcoming'),
                            ('PAID', 'Paid'),
                          ]) ...[
                            ChoiceChip(
                              label: Text(entry.$2),
                              selected: _filter == entry.$1,
                              onSelected: (_) =>
                                  setState(() => _filter = entry.$1),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (filtered.isEmpty)
                      StudentEmptyCard(
                        icon: Icons.filter_list_off_rounded,
                        title: 'No matching installments',
                        message:
                            'No installments match the selected status filter.',
                        actionLabel: 'Show all',
                        onAction: () => setState(() => _filter = 'ALL'),
                      )
                    else
                      InstallmentTimeline(
                        installments: filtered,
                        currency: detail.currency,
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

  List<FeeInstallment> _applyFilter(List<FeeInstallment> items) {
    return switch (_filter) {
      'OVERDUE' => items.where((item) => item.isOverdue).toList(),
      'UPCOMING' => items
          .where((item) => !item.isPaid && !item.isOverdue)
          .toList(),
      'PAID' => items.where((item) => item.isPaid).toList(),
      _ => items,
    };
  }
}
