import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    this.onTap,
  });

  final Map<String, dynamic> notification;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final unread = notification['readAt'] == null;
    final type = studentString(notification['type'], 'GENERAL').toUpperCase();
    final (icon, iconColor, iconBg) = _categoryVisual(type, palette, unread);

    return StudentSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      color: unread
          ? palette.secondarySurface.withValues(
              alpha: palette.dark ? 0.55 : 0.45,
            )
          : palette.surface,
      borderColor: unread
          ? palette.teal.withValues(alpha: 0.45)
          : palette.border.withValues(alpha: 0.65),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        studentString(notification['title']),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: StudentTypography.cardTitle.copyWith(
                          fontSize: 15,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          studentRelativeTime(notification['createdAt']),
                          style: StudentTypography.secondaryInfo.copyWith(
                            fontSize: 11.5,
                            color: unread
                                ? palette.primary
                                : palette.textMuted,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: palette.teal,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  studentString(notification['body']),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.body.copyWith(
                    fontSize: 13.5,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static (IconData, Color, Color) _categoryVisual(
    String type,
    StudentPalette palette,
    bool unread,
  ) {
    return switch (type) {
      _ when type.startsWith('FEE_') => (
        Icons.receipt_long_rounded,
        palette.teal,
        palette.lightTeal,
      ),
      _ when type.contains('ATTENDANCE') => (
        Icons.fact_check_rounded,
        palette.teal,
        palette.lightTeal,
      ),
      _ when type.contains('TIMETABLE') || type.contains('CLASS') => (
        Icons.calendar_month_rounded,
        palette.indigoAccent,
        palette.lavender,
      ),
      _ when type.contains('DEVICE') || type.contains('SECURITY') => (
        Icons.phonelink_lock_rounded,
        palette.warning,
        palette.amber,
      ),
      _ when type.contains('MATERIAL') || type.contains('STUDY') => (
        Icons.folder_copy_rounded,
        palette.blueAccent,
        palette.lightBlue,
      ),
      _ => (
        unread
            ? Icons.notifications_active_rounded
            : Icons.notifications_none_rounded,
        unread ? palette.primary : palette.textSecondary,
        unread ? palette.active : palette.field,
      ),
    };
  }
}
