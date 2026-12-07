import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../../core/theme/teacher_theme.dart';

class PasswordRequirementItem {
  const PasswordRequirementItem({required this.label, required this.validator});

  final String label;
  final bool Function(String) validator;
}

class PasswordRequirementsWidget extends StatelessWidget {
  const PasswordRequirementsWidget({super.key, required this.password});

  final String password;

  static final List<PasswordRequirementItem> requirements = [
    PasswordRequirementItem(
      label: 'At least 12 characters',
      validator: (p) => p.length >= 12,
    ),
    PasswordRequirementItem(
      label: 'One uppercase letter (A-Z)',
      validator: (p) => RegExp(r'[A-Z]').hasMatch(p),
    ),
    PasswordRequirementItem(
      label: 'One lowercase letter (a-z)',
      validator: (p) => RegExp(r'[a-z]').hasMatch(p),
    ),
    PasswordRequirementItem(
      label: 'One number (0-9)',
      validator: (p) => RegExp(r'[0-9]').hasMatch(p),
    ),
    PasswordRequirementItem(
      label: 'One special character (!@#\$%^&*)',
      validator: (p) => RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(p),
    ),
  ];

  static bool isAllMet(String p) {
    return requirements.every((req) => req.validator(p));
  }

  @override
  Widget build(BuildContext context) {
    final studentPalette = Theme.of(context).extension<StudentPalette>();
    final teacherPalette = Theme.of(context).extension<TeacherPalette>();
    final surfaceColor =
        studentPalette?.secondarySurface ??
        teacherPalette?.secondarySurface ??
        AppColors.secondarySurface;
    final borderColor =
        studentPalette?.border ?? teacherPalette?.border ?? AppColors.border;
    final textPrimary =
        studentPalette?.textPrimary ??
        teacherPalette?.textPrimary ??
        AppColors.textPrimary;
    final textMuted =
        studentPalette?.textMuted ??
        teacherPalette?.textMuted ??
        AppColors.textMuted;
    final successColor =
        studentPalette?.success ??
        teacherPalette?.success ??
        AppColors.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Password Requirements:',
            style: TextStyle(
              color: textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...requirements.map((req) {
            final met = req.validator(password);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 18,
                    width: 18,
                    decoration: BoxDecoration(
                      color: met
                          ? successColor.withValues(alpha: 0.16)
                          : borderColor.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      met ? Icons.check_rounded : Icons.close_rounded,
                      size: 12,
                      color: met ? successColor : textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      req.label,
                      style: TextStyle(
                        color: met ? textPrimary : textMuted,
                        fontSize: 13,
                        fontWeight: met ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
