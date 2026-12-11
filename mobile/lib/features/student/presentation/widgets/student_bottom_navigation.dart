import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';

class StudentBottomNavigation extends StatelessWidget {
  const StudentBottomNavigation({
    super.key,
    required this.index,
    required this.onChanged,
  });

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final nearbyActive = index == 2;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(
            color: palette.border.withValues(alpha: 0.7),
            width: 0.8,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: (palette.dark ? Colors.black : const Color(0xff102a43))
                .withValues(alpha: palette.dark ? 0.35 : 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: palette.surface,
            indicatorColor: palette.active,
            indicatorShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
            height: 70,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 22,
                color: selected ? palette.primary : palette.textSecondary,
              );
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return StudentTypography.secondaryInfo.copyWith(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? palette.primary : palette.textSecondary,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (destination) {
              if (destination == 4) {
                Scaffold.of(context).openEndDrawer();
                return;
              }
              onChanged(destination);
            },
            animationDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              const NavigationDestination(
                icon: Icon(Icons.fact_check_outlined),
                selectedIcon: Icon(Icons.fact_check_rounded),
                label: 'Attendance',
              ),
              NavigationDestination(
                icon: _NearbyNavIcon(active: nearbyActive),
                selectedIcon: const _NearbyNavIcon(active: true),
                label: 'Scan',
              ),
              const NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Timetable',
              ),
              const NavigationDestination(
                icon: Icon(Icons.menu_rounded),

                label: 'Menu',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NearbyNavIcon extends StatelessWidget {
  const _NearbyNavIcon({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Container(
      width: 50,
      height: 40,
      decoration: BoxDecoration(
        gradient: active ? palette.header : palette.actionGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active
              ? studentSignature
              : studentSignature.withValues(alpha: 0.45),
          width: active ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: studentSignature.withValues(alpha: active ? 0.35 : 0.16),
            blurRadius: active ? 10 : 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Icon(
        Icons.bluetooth_searching_rounded,
        size: 30,
        color: Colors.white,
      ),
    );
  }
}
