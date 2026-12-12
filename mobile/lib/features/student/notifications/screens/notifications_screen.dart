import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/notification_card.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;
  bool _updating = false;

  void _refresh() {
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationsProvider);
    ref.invalidate(studentDashboardProvider);
  }

  Future<void> _markRead([String? id]) async {
    if (_updating) return;
    setState(() => _updating = true);
    try {
      final repo = ref.read(studentRepositoryProvider);
      if (id == null) {
        await repo.readAllNotifications();
      } else {
        await repo.readNotification(id);
      }
      if (mounted) {
        _refresh();
        if (id == null) {
          showStudentSnackBar(
            context,
            message: 'All notifications marked as read.',
            isSuccess: true,
          );
        }
      }
    } catch (_) {
      if (mounted) {
        showStudentSnackBar(
          context,
          message: 'Could not update the inbox. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  void _open(Map<String, dynamic> item) {
    final palette = StudentPalette.of(context);
    final type = studentString(item['type'], 'GENERAL');
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.38,
        maxChildSize: 0.88,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            24,
            4,
            24,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.secondarySurface,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    studentDisplayName(type.replaceAll('_', ' ')),
                    style: StudentTypography.secondaryInfo.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
                Text(
                  '${studentDate(item['createdAt'])} · ${studentTime(item['createdAt'])}',
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              studentString(item['title']),
              style: StudentTypography.largePageTitle.copyWith(
                fontSize: 22,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),
            SelectableText(
              studentString(item['body']),
              style: StudentTypography.body.copyWith(
                fontSize: 15,
                height: 1.55,
                color: palette.textPrimary,
              ),
            ),
            if (item['attendanceCorrectionRequestId']
                case final String requestId)
              TextButton(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  router.push(
                    '/student/attendance/correction-requests/$requestId',
                  );
                },
                child: const Text('View attendance request'),
              ),
            if (type.toUpperCase().startsWith('FEE_'))
              TextButton.icon(
                onPressed: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  router.push(
                    type.toUpperCase().contains('PAYMENT')
                        ? '/student/fees/payments'
                        : '/student/fees',
                  );
                },
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: Text(
                  type.toUpperCase().contains('PAYMENT')
                      ? 'View payment history'
                      : 'Open My Fees',
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
    if (item['readAt'] == null) {
      _markRead(studentString(item['id']));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final unreadFromProvider = ref
        .watch(unreadNotificationsProvider)
        .asData
        ?.value;

    return StudentAsyncPage(
      value: ref.watch(notificationsProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 5)),
      onRefresh: () async => _refresh(),
      builder: (data) {
        final allItems = studentMaps(data['notifications']);
        final computedUnread =
            unreadFromProvider ??
            allItems.where((item) => item['readAt'] == null).length;

        final filtered = allItems
            .where((item) => !_unreadOnly || item['readAt'] == null)
            .toList();

        final groups = <String, List<Map<String, dynamic>>>{};
        for (final item in filtered) {
          final label = studentDateGroupLabel(item['createdAt']);
          groups.putIfAbsent(label, () => []).add(item);
        }

        return StudentPage(
          title: 'Notifications',
          subtitle: computedUnread > 0
              ? '$computedUnread unread ${computedUnread == 1 ? 'message' : 'messages'}'
              : 'All caught up',
          showBack: true,
          actions: [
            TextButton.icon(
              onPressed: _updating || computedUnread == 0
                  ? null
                  : () => _markRead(),
              icon: _updating
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.done_all_rounded, size: 17),
              label: const Text('Mark all read'),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text('All (${allItems.length})'),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('Unread ($computedUnread)'),
                        ),
                      ],
                      selected: {_unreadOnly},
                      onSelectionChanged: (selection) =>
                          setState(() => _unreadOnly = selection.single),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (groups.isEmpty)
                StudentEmptyCard(
                  icon: _unreadOnly
                      ? Icons.mark_email_read_outlined
                      : Icons.notifications_none_rounded,
                  title: _unreadOnly
                      ? 'No unread notifications'
                      : 'You’re all caught up',
                  message: _unreadOnly
                      ? 'You have read all your notifications.'
                      : 'Institution updates and class announcements will appear here.',
                  actionLabel: _unreadOnly ? 'Show all' : null,
                  onAction: _unreadOnly
                      ? () => setState(() => _unreadOnly = false)
                      : null,
                )
              else
                for (final group in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 8, left: 2),
                    child: Text(
                      group.key,
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (final item in group.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: NotificationCard(
                        notification: item,
                        onTap: () => _open(item),
                      ),
                    ),
                  const SizedBox(height: 6),
                ],
            ],
          ),
        );
      },
    );
  }
}
