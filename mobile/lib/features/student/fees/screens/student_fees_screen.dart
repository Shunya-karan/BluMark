import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../models/fee_overview.dart';
import '../providers/fee_providers.dart';
import '../widgets/fee_assignment_card.dart';
import '../widgets/fee_balance_card.dart';
import '../widgets/upcoming_payment_card.dart';
import 'fee_details_screen.dart';

class StudentFeesScreen extends ConsumerWidget {
  const StudentFeesScreen({super.key, this.assignmentId});

  final String? assignmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (assignmentId != null && assignmentId!.isNotEmpty) {
      return FeeDetailsScreen(assignmentId: assignmentId!);
    }
    return const _StudentFeesOverviewView();
  }
}

class _StudentFeesOverviewView extends ConsumerWidget {
  const _StudentFeesOverviewView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final selectedYear = ref.watch(feeAcademicYearProvider);
    final overviewAsync = ref.watch(feeOverviewProvider);

    return RefreshIndicator(
      color: palette.teal,
      backgroundColor: palette.surface,
      onRefresh: () async => ref.invalidate(feeOverviewProvider),
      child: StudentPage(
        title: 'My Fees',
        showBack: true,
        actions: [
          IconButton(
            onPressed: () => context.push('/student/notifications'),
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            onPressed: () => ref.invalidate(feeOverviewProvider),
            tooltip: 'Refresh fees',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        child: overviewAsync.when(
          loading: () => const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentSkeletonBox(height: 196, radius: 20),
              SizedBox(height: 14),
              StudentSkeletonBox(height: 112, radius: 16),
              SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: StudentSkeletonBox(height: 82, radius: 16)),
                  SizedBox(width: 10),
                  Expanded(child: StudentSkeletonBox(height: 82, radius: 16)),
                ],
              ),
              SizedBox(height: 14),
              StudentSkeletonBox(height: 132, radius: 16),
            ],
          ),
          error: (error, _) => StudentEmptyCard(
            icon: Icons.cloud_off_outlined,
            title: 'Fees are unavailable',
            message: studentFriendlyError(
              error,
              'Try again or contact your institution’s accounts office.',
            ),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(feeOverviewProvider),
          ),
          data: (data) => _OverviewBody(
            data: data,
            selectedYear: selectedYear,
            onSelectYear: (year) =>
                ref.read(feeAcademicYearProvider.notifier).state = year,
          ),
        ),
      ),
    );
  }
}

class _OverviewBody extends StatelessWidget {
  const _OverviewBody({
    required this.data,
    required this.selectedYear,
    required this.onSelectYear,
  });

  final FeeOverviewData data;
  final String? selectedYear;
  final ValueChanged<String?> onSelectYear;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final years = data.availableAcademicYears;
    final assignments = data.assignments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (years.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All years'),
                  selected: selectedYear == null,
                  onSelected: (_) => onSelectYear(null),
                ),
                for (final year in years) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(year),
                    selected: selectedYear == year,
                    onSelected: (_) =>
                        onSelectYear(selectedYear == year ? null : year),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (assignments.isEmpty) ...[
          StudentEmptyCard(
            icon: Icons.receipt_long_outlined,
            title: 'No fees assigned',
            message: selectedYear == null
                ? 'Your institution’s fee assignments and payment schedules will appear here once assigned.'
                : 'No fee assignments were found for $selectedYear.',
            actionLabel: selectedYear != null ? 'Show all years' : null,
            onAction: selectedYear != null ? () => onSelectYear(null) : null,
          ),
        ] else ...[
          FeeBalanceCard(
            summary: data.summary,
            title: selectedYear == null
                ? 'Total outstanding balance'
                : 'Outstanding ($selectedYear)',
          ),
          const SizedBox(height: 14),
          UpcomingPaymentCard(
            summary: data.summary,
            onViewInstallments: (assignmentId) =>
                context.push('/student/fees/$assignmentId/installments'),
          ),
          const SizedBox(height: 18),
          const StudentSectionTitle(title: 'Explore fees'),
          _QuickNavigationGrid(
            onInstallments: () {
              if (assignments.length == 1) {
                context.push(
                  '/student/fees/${assignments.first.id}/installments',
                );
              } else {
                context.push('/student/fees/installments');
              }
            },
            onPayments: () => context.push('/student/fees/payments'),
            onReceipts: () => context.push('/student/fees/receipts'),
            onDetails: () => context.push('/student/fees/${assignments.first.id}'),
            detailsSubtitle: assignments.length > 1
                ? 'Open ${assignments.first.name}'
                : 'Breakdown & adjustments',
          ),
          const SizedBox(height: 20),
          StudentSectionTitle(
            title: 'Assigned fees (${assignments.length})',
          ),
          for (final item in assignments)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FeeAssignmentCard(
                assignment: item,
                onTap: () => context.push('/student/fees/${item.id}'),
              ),
            ),
        ],
        const SizedBox(height: 8),
        StudentSurfaceCard(
          color: palette.field,
          elevated: false,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: palette.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Fee balances are verified and maintained by your institution. If a recent payment or concession is missing, contact your accounts office.',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickNavigationGrid extends StatelessWidget {
  const _QuickNavigationGrid({
    required this.onInstallments,
    required this.onPayments,
    required this.onReceipts,
    required this.onDetails,
    required this.detailsSubtitle,
  });

  final VoidCallback onInstallments;
  final VoidCallback onPayments;
  final VoidCallback onReceipts;
  final VoidCallback onDetails;
  final String detailsSubtitle;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _NavTile(
                icon: Icons.timeline_rounded,
                iconColor: palette.teal,
                iconBg: palette.lightTeal,
                title: 'Installments',
                subtitle: 'Schedule & due dates',
                onTap: onInstallments,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _NavTile(
                icon: Icons.payments_outlined,
                iconColor: palette.blueAccent,
                iconBg: palette.lightBlue,
                title: 'Payments',
                subtitle: 'History & status',
                onTap: onPayments,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _NavTile(
                icon: Icons.picture_as_pdf_outlined,
                iconColor: palette.indigoAccent,
                iconBg: palette.lavender,
                title: 'Receipts',
                subtitle: 'Download PDFs',
                onTap: onReceipts,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _NavTile(
                icon: Icons.summarize_outlined,
                iconColor: palette.warning,
                iconBg: palette.amber,
                title: 'Fee details',
                subtitle: detailsSubtitle,
                onTap: onDetails,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return StudentSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StudentTypography.cardTitle.copyWith(
              color: palette.textPrimary,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StudentTypography.secondaryInfo.copyWith(
              color: palette.textSecondary,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
