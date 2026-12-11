import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';

class TeacherBottomNavigation extends StatelessWidget {
  const TeacherBottomNavigation({super.key, required this.currentIndex});

  final int currentIndex;

  void _navigate(BuildContext context, int index) {
    if (index == currentIndex) return;
    switch (index) {
      case 0:
        context.go('/teacher');
        break;
      case 1:
        context.go('/teacher/classes');
        break;
      case 2:
        context.go('/teacher/attendance');
        break;
      case 3:
        context.go('/teacher/timetable');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final compact = isCompactPhone(context);
    final labelSize = MediaQuery.textScalerOf(context).scale(11);
    final hideLabels = compact && labelSize > 14;
    final height =
        (compact ? 64.0 : 68.0) +
        (hideLabels ? 0 : (labelSize - 11).clamp(0.0, double.infinity) * 1.45);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.divider, width: 1)),
        boxShadow: palette.dark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF102A43).withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, -3),
                ),
              ],
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              child: _NavTabItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: 'Home',
                selected: currentIndex == 0,
                hideLabel: hideLabels,
                onTap: () => _navigate(context, 0),
              ),
            ),
            Expanded(
              child: _NavTabItem(
                icon: Icons.class_outlined,
                selectedIcon: Icons.class_rounded,
                label: 'Classes',
                selected: currentIndex == 1,
                hideLabel: hideLabels,
                onTap: () => _navigate(context, 1),
              ),
            ),
            Expanded(
              child: _CenterAttendanceTab(
                selected: currentIndex == 2,
                hideLabel: hideLabels,
                onTap: () => _navigate(context, 2),
              ),
            ),
            Expanded(
              child: _NavTabItem(
                icon: Icons.calendar_month_outlined,
                selectedIcon: Icons.calendar_month_rounded,
                label: 'Timetable',
                selected: currentIndex == 3,
                hideLabel: hideLabels,
                onTap: () => _navigate(context, 3),
              ),
            ),
            Expanded(
              child: _NavTabItem(
                icon: Icons.menu_rounded,
                selectedIcon: Icons.menu_rounded,
                label: 'Menu',
                selected: currentIndex == 4,
                hideLabel: hideLabels,
                onTap: () => Scaffold.of(context).openEndDrawer(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.hideLabel,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final bool hideLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final fg = selected ? palette.primaryAction : palette.textSecondary;

    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? palette.active : Colors.transparent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Icon(
                    selected ? selectedIcon : icon,
                    size: 22,
                    color: fg,
                  ),
                ),
                if (!hideLabel) ...[
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: teacherFontFamily,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterAttendanceTab extends StatelessWidget {
  const _CenterAttendanceTab({
    required this.selected,
    required this.hideLabel,
    required this.onTap,
  });

  final bool selected;
  final bool hideLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return Semantics(
      selected: selected,
      button: true,
      label: 'Attendance',
      child: Tooltip(
        message: 'Attendance',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 36,
                decoration: BoxDecoration(
                  gradient: palette.actionGradient,
                  borderRadius: BorderRadius.circular(13),
                  border: selected
                      ? Border.all(color: palette.brandAccent, width: 1.5)
                      : null,
                  boxShadow: palette.dark
                      ? null
                      : [
                          BoxShadow(
                            color: palette.primaryAction.withValues(
                              alpha: 0.25,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: const Icon(
                  Icons.bluetooth_searching_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              if (!hideLabel) ...[
                const SizedBox(height: 2),
                Text(
                  'Attendance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: teacherFontFamily,
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? palette.primaryAction
                        : palette.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
