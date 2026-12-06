import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.onTab, this.unreadCount = 0});

  final ValueChanged<int> onTab;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final items = [
      (
        'My subjects',
        Icons.menu_book_rounded,
        palette.blueAccent,
        palette.lightBlue,
        false,
        () => context.push('/student/subjects'),
      ),
      (
        'Study materials',
        Icons.folder_copy_rounded,
        palette.teal,
        palette.lightTeal,
        false,
        () => context.push('/student/materials'),
      ),
      (
        'Timetable',
        Icons.calendar_month_rounded,
        palette.indigoAccent,
        palette.lavender,
        false,
        () => onTab(3),
      ),
      (
        'Notifications',
        Icons.notifications_rounded,
        palette.coralAccent,
        palette.coral,
        unreadCount > 0,
        () => context.push('/student/notifications'),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = constraints.maxWidth < 310 || scale > 1.25 ? 2 : 4;
        const spacing = 10.0;
        final tileWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final (label, icon, iconColor, badgeBg, hasDot, action) in items)
              SizedBox(
                width: tileWidth,
                child: StudentSurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  radius: 16,
                  onTap: action,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(icon, color: iconColor, size: 21),
                          ),
                          if (hasDot)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: palette.error,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.surface,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 30),
                        child: Center(
                          child: Text(
                            columns == 4 &&
                                    constraints.maxWidth < 355 &&
                                    label == 'Notifications'
                                ? 'Alerts'
                                : label,
                            semanticsLabel: label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: StudentTypography.secondaryInfo.copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
