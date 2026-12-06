import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';

class WeekdaySelector extends StatelessWidget {
  const WeekdaySelector({
    super.key,
    required this.selected,
    required this.weekStart,
    required this.onChanged,
    this.classCounts = const {},
  });

  final int selected;
  final DateTime weekStart;
  final ValueChanged<int> onChanged;
  final Map<int, int> classCounts;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final now = DateTime.now();
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 7,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final day = index + 1;
          final date = weekStart.add(Duration(days: index));
          final isSelected = day == selected;
          final isToday = DateUtils.isSameDay(date, now);
          final hasClasses = (classCounts[day] ?? 0) > 0;

          return Semantics(
            selected: isSelected,
            button: true,
            label: '${names[index]} ${date.day}',
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onChanged(day),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                width: 54,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  gradient: isSelected ? palette.actionGradient : null,
                  color: isSelected ? null : palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? Colors.transparent
                        : isToday
                        ? palette.teal
                        : palette.border,
                    width: isToday && !isSelected ? 1.4 : 0.9,
                  ),
                  boxShadow: isSelected ? palette.cardShadow : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      names[index],
                      style: StudentTypography.secondaryInfo.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.9)
                            : isToday
                            ? palette.teal
                            : palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${date.day}',
                      style: StudentTypography.cardTitle.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? Colors.white : palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hasClasses
                            ? (isSelected ? Colors.white : palette.teal)
                            : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
