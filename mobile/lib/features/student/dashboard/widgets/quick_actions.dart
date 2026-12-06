import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/student_theme.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.onTab});
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final items = [
      (
        'My subjects',
        Icons.menu_book_outlined,
        palette.lightBlue,
        () => context.push('/student/subjects'),
      ),
      (
        'Study materials',
        Icons.folder_open_rounded,
        palette.lightTeal,
        () => context.push('/student/materials'),
      ),
      (
        'Timetable',
        Icons.calendar_month_outlined,
        palette.lavender,
        () => onTab(3),
      ),
      (
        'Notifications',
        Icons.notifications_outlined,
        palette.rose,
        () => context.push('/student/notifications'),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth < 340 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.3
            ? 2
            : 4;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, icon, tint, action) in items)
              SizedBox(
                width: (constraints.maxWidth - 8 * (columns - 1)) / columns,
                child: Card(
                  color: tint,
                  margin: EdgeInsets.zero,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: action,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 14,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, color: palette.primary),
                          const SizedBox(height: 8),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
