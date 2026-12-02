import 'package:blumark/core/widgets/phone_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../providers/teacher_providers.dart';

final teacherNotificationsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, page) {
      return ref.watch(teacherRepositoryProvider).getNotifications(page);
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

  @override
  Widget build(BuildContext context) {
    final provider = teacherNotificationsProvider(_page);
    final inbox = ref.watch(provider);
    final totalPages =
        (inbox.valueOrNull?['pagination'] as Map?)?['totalPages'] as int? ?? 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Notifications')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: inbox.when(
          data: (data) {
            final notifications = data['notifications'] as List<dynamic>;
            if (notifications.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pageInsets(context),
                children: const [
                  SizedBox(height: 48),
                  Text('No notifications yet', textAlign: TextAlign.center),
                ],
              );
            }
            return ListView.separated(
              key: ValueKey(_page),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pageInsets(context),
              itemCount: notifications.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.lightBlue,
                    child: Icon(
                      Icons.notifications_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(
                    notification['title'] ?? 'Notification',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(notification['body'] ?? ''),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: pageInsets(context),
            children: [
              const SizedBox(height: 48),
              const Text(
                'Could not load notifications.',
                textAlign: TextAlign.center,
              ),
              Text(error.toString(), textAlign: TextAlign.center),
              TextButton(
                onPressed: () => ref.invalidate(provider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _page > 1 || totalPages > 1
          ? SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: _page > 1 ? () => setState(() => _page--) : null,
                    child: const Text('Previous'),
                  ),
                  TextButton(
                    onPressed: _page < totalPages
                        ? () => setState(() => _page++)
                        : null,
                    child: const Text('Next'),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}
