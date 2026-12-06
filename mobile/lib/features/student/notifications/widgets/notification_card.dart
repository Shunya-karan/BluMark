import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class NotificationCard extends StatelessWidget {
  const NotificationCard({super.key, required this.notification});
  final Map<String, dynamic> notification;
  @override
  Widget build(BuildContext context) {
    final unread = notification['readAt'] == null;
    final palette = StudentPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: unread ? palette.rose : palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unread
              ? palette.primary.withValues(alpha: .25)
              : palette.border,
        ),
      ),
      child: ListTile(
        leading: Icon(
          unread
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          color: unread ? palette.primary : palette.textMuted,
        ),
        title: Text(
          studentString(notification['title']),
          style: TextStyle(
            fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        subtitle: Text(
          studentString(notification['body']),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          studentDate(notification['createdAt']),
          style: TextStyle(color: palette.textMuted, fontSize: 11),
        ),
      ),
    );
  }
}
