import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class RecentNotificationsCard extends StatelessWidget {
  const RecentNotificationsCard({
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: StudentSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: unread
            ? palette.secondarySurface.withValues(
                alpha: palette.dark ? 0.55 : 0.45,
              )
            : palette.surface,
        borderColor: unread
            ? palette.teal.withValues(alpha: 0.4)
            : palette.border.withValues(alpha: 0.65),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: unread ? palette.active : palette.lightBlue,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                unread
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 19,
                color: unread ? palette.primary : palette.textSecondary,
              ),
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
                          studentString(notification['title']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StudentTypography.cardTitle.copyWith(
                            fontSize: 14.5,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        studentRelativeTime(notification['createdAt']),
                        style: StudentTypography.secondaryInfo.copyWith(
                          fontSize: 11.5,
                          color: unread ? palette.primary : palette.textMuted,
                          fontWeight: unread
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    studentString(notification['body']),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: StudentTypography.body.copyWith(
                      fontSize: 13,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (unread) ...[
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette.teal,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
