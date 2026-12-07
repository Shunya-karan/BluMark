import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../presentation/widgets/teacher_ui.dart';

class TeacherQuickActions extends StatelessWidget {
  const TeacherQuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final items = [
      (
        icon: Icons.class_outlined,
        label: 'My Classes',
        subtitle: 'Assigned groups',
        color: palette.primaryAction,
        tint: palette.tealTint,
        onTap: () => context.go('/teacher/classes'),
      ),
      (
        icon: Icons.badge_outlined,
        label: 'Students',
        subtitle: 'Class directory',
        color: palette.info,
        tint: palette.blueTint,
        onTap: () => context.push('/teacher/students'),
      ),
      (
        icon: Icons.folder_copy_outlined,
        label: 'Materials',
        subtitle: 'Files & notes',
        color: palette.indigoAccent,
        tint: palette.indigoTint,
        onTap: () => context.push('/teacher/materials'),
      ),
      (
        icon: Icons.history_rounded,
        label: 'History',
        subtitle: 'Past sessions',
        color: palette.success,
        tint: palette.greenTint,
        onTap: () => context.push('/teacher/attendance/history'),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TeacherSectionHeading(title: 'Quick actions'),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final twoCol = constraints.maxWidth / scale >= 245;
            final itemWidth = twoCol
                ? (constraints.maxWidth - 10) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final item in items)
                  SizedBox(
                    width: itemWidth,
                    child: TeacherSurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      onTap: item.onTap,
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: item.tint,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              item.icon,
                              size: 20,
                              color: item.color,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TeacherTypography.cardHeading.copyWith(
                                    fontSize: 14,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TeacherTypography.supporting.copyWith(
                                    fontSize: 11.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
