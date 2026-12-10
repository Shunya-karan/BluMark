import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

final _teacherNotificationsPageProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({int page, bool? unread})>((ref, args) {
      return ref
          .read(teacherRepositoryProvider)
          .getNotifications(args.page, limit: 20, unread: args.unread);
    });

class TeacherNotificationsScreen extends ConsumerStatefulWidget {
  const TeacherNotificationsScreen({super.key});

  @override
  ConsumerState<TeacherNotificationsScreen> createState() =>
      _TeacherNotificationsScreenState();
}

class _TeacherNotificationsScreenState
    extends ConsumerState<TeacherNotificationsScreen> {
  int _page = 1;
  bool _unreadOnly = false;
  bool _marking = false;

  Future<void> _markRead({String? id}) async {
    if (_marking) return;
    setState(() => _marking = true);
    try {
      final repository = ref.read(teacherRepositoryProvider);
      if (id == null) {
        await repository.markAllNotificationsRead();
      } else {
        await repository.markNotificationRead(id);
      }
      ref.invalidate(_teacherNotificationsPageProvider);
      ref.invalidate(teacherUnreadNotificationsCountProvider);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update notifications. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final key = (page: _page, unread: _unreadOnly ? true : null);
    final inboxAsync = ref.watch(_teacherNotificationsPageProvider(key));
    final unreadCount =
        ref.watch(teacherUnreadNotificationsCountProvider).asData?.value ?? 0;

    final pagination = teacherMap(inboxAsync.asData?.value['pagination']);
    final totalPages = teacherInt(pagination['totalPages']) > 0
        ? teacherInt(pagination['totalPages'])
        : 1;

    return TeacherSubpageScaffold(
      title: 'Notifications',
      subtitle: unreadCount > 0 ? '$unreadCount unread' : 'All caught up',
      actions: [
        IconButton(
          tooltip: 'Mark all as read',
          onPressed: _marking || unreadCount == 0 ? null : () => _markRead(),
          icon: const Icon(Icons.done_all),
        ),
        IconButton(
          tooltip: 'Refresh',
          onPressed: () {
            ref.invalidate(_teacherNotificationsPageProvider(key));
            ref.invalidate(teacherUnreadNotificationsCountProvider);
          },
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      bottomNavigationBar: _page > 1 || totalPages > 1
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(top: BorderSide(color: palette.divider)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: _page > 1
                          ? () => setState(() => _page--)
                          : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('Previous'),
                    ),
                    Text(
                      'Page $_page of $totalPages',
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _page < totalPages
                          ? () => setState(() => _page++)
                          : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text('Next'),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: RefreshIndicator(
        color: palette.primaryAction,
        onRefresh: () async {
          ref.invalidate(_teacherNotificationsPageProvider(key));
          ref.invalidate(teacherUnreadNotificationsCountProvider);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isCompactPhone(context) ? 14 : 16,
            10,
            isCompactPhone(context) ? 14 : 16,
            24,
          ),
          children: [
            SegmentedButton<bool>(
              segments: [
                const ButtonSegment<bool>(
                  value: false,
                  label: Text('All'),
                  icon: Icon(Icons.inbox_outlined, size: 18),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(
                    unreadCount > 0 ? 'Unread ($unreadCount)' : 'Unread',
                  ),
                  icon: const Icon(Icons.mark_email_unread_outlined, size: 18),
                ),
              ],
              selected: {_unreadOnly},
              onSelectionChanged: (sel) {
                setState(() {
                  _unreadOnly = sel.first;
                  _page = 1;
                });
              },
            ),
            const SizedBox(height: 14),
            inboxAsync.when(
              data: (data) {
                final notifications = teacherMaps(data['notifications']);
                if (notifications.isEmpty) {
                  return TeacherEmptyState(
                    icon: _unreadOnly
                        ? Icons.mark_email_read_outlined
                        : Icons.notifications_none_rounded,
                    title: _unreadOnly
                        ? 'No unread notifications'
                        : 'No notifications yet',
                    message: _unreadOnly
                        ? 'You have no unread announcements right now.'
                        : 'Institution announcements and attendance updates will appear here.',
                    actionLabel: _unreadOnly ? 'Show all' : null,
                    onAction: _unreadOnly
                        ? () => setState(() {
                            _unreadOnly = false;
                            _page = 1;
                          })
                        : null,
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _buildGroupedList(context, notifications, palette),
                );
              },
              loading: () => const Column(
                children: [
                  TeacherSkeletonBox(height: 86),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 86),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 86),
                ],
              ),
              error: (error, _) => TeacherErrorState(
                message: teacherFriendlyError(
                  error,
                  'Could not load notifications.',
                ),
                onRetry: () =>
                    ref.invalidate(_teacherNotificationsPageProvider(key)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroupedList(
    BuildContext context,
    List<Map<String, dynamic>> notifications,
    TeacherPalette palette,
  ) {
    final widgets = <Widget>[];
    String? currentGroup;

    for (final item in notifications) {
      final group = teacherDateGroupLabel(item['createdAt']);
      if (group != currentGroup) {
        currentGroup = group;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              group,
              style: TeacherTypography.supporting.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
          ),
        );
      }

      widgets.add(
        _NotificationCard(
          item: item,
          palette: palette,
          onRead: (id) => _markRead(id: id),
        ),
      );
      widgets.add(const SizedBox(height: 10));
    }

    return widgets;
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.palette,
    required this.onRead,
  });

  final Map<String, dynamic> item;
  final TeacherPalette palette;
  final void Function(String) onRead;

  @override
  Widget build(BuildContext context) {
    final title = teacherString(item['title'], 'Notification');
    final body = teacherString(item['body']);
    final type = teacherString(item['type'], 'GENERAL').toUpperCase();
    final unread = item['readAt'] == null;
    final createdAt = item['createdAt'];

    final (icon, accent, tint) = _categoryVisuals(type, palette);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      color: unread ? palette.tealTint : palette.surface,
      borderColor: unread ? palette.brandAccent.withValues(alpha: 0.55) : null,
      onTap: () {
        if (unread && item['id'] is String) onRead(item['id'] as String);
        _showDetailSheet(context, item, icon, accent, tint, palette);
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TeacherTypography.cardHeading.copyWith(
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    if (unread) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.brandAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.body.copyWith(
                      fontSize: 13.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      teacherRelativeTime(createdAt),
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11.5,
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '· ${teacherDisplayName(type.replaceAll('_', ' '))}',
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11.5,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static (IconData, Color, Color) _categoryVisuals(
    String type,
    TeacherPalette palette,
  ) {
    if (type.contains('ATTENDANCE')) {
      return (
        Icons.bluetooth_searching_rounded,
        palette.primaryAction,
        palette.tealTint,
      );
    }
    if (type.contains('MATERIAL')) {
      return (
        Icons.folder_copy_outlined,
        palette.indigoAccent,
        palette.indigoTint,
      );
    }
    if (type.contains('TIMETABLE') || type.contains('SCHEDULE')) {
      return (Icons.calendar_month_rounded, palette.info, palette.blueTint);
    }
    if (type.contains('ALERT') || type.contains('WARNING')) {
      return (Icons.warning_amber_rounded, palette.warning, palette.amberTint);
    }
    return (
      Icons.notifications_outlined,
      palette.primaryAction,
      palette.tealTint,
    );
  }

  void _showDetailSheet(
    BuildContext context,
    Map<String, dynamic> item,
    IconData icon,
    Color accent,
    Color tint,
    TeacherPalette palette,
  ) {
    final title = teacherString(item['title'], 'Notification');
    final body = teacherString(item['body']);
    final type = teacherString(item['type'], 'GENERAL').replaceAll('_', ' ');

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          teacherDisplayName(type),
                          style: TeacherTypography.supporting.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${teacherDate(item['createdAt'])} · ${teacherTime(item['createdAt'])}',
                          style: TeacherTypography.supporting.copyWith(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TeacherTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              if (body.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  body,
                  style: TeacherTypography.body.copyWith(
                    color: palette.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
              if (item['attendanceCorrectionRequestId']
                  case final String requestId)
                TextButton(
                  onPressed: () {
                    final router = GoRouter.of(ctx);
                    Navigator.of(ctx).pop();
                    router.push(
                      '/teacher/attendance/correction-requests/$requestId',
                    );
                  },
                  child: const Text('View attendance request'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
