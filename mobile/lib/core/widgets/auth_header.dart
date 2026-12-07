import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/student_theme.dart';
import '../theme/teacher_theme.dart';

class AuthHeader extends StatelessWidget implements PreferredSizeWidget {
  const AuthHeader({
    super.key,
    this.onBack,
    this.backLabel = 'Back',
    this.isLoading = false,
    this.logoHeight = 40.0,
    this.showLogo = true,
  });

  final VoidCallback? onBack;
  final String backLabel;
  final bool isLoading;
  final double logoHeight;
  final bool showLogo;

  @override
  Size get preferredSize => Size.fromHeight(showLogo ? 80.0 : kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final studentPalette = Theme.of(context).extension<StudentPalette>();
    final teacherPalette = Theme.of(context).extension<TeacherPalette>();
    final isDark =
        studentPalette?.dark ?? teacherPalette?.dark ?? false;
    final foregroundColor =
        studentPalette?.textPrimary ??
        teacherPalette?.textPrimary ??
        AppColors.textPrimary;
    final spinnerColor =
        studentPalette?.teal ??
        teacherPalette?.primaryAction ??
        AppColors.primary;

    return AppBar(
      toolbarHeight: showLogo ? 80.0 : kToolbarHeight,
      backgroundColor: Colors.transparent,
      foregroundColor: foregroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      title: showLogo
          ? Image.asset(
              isDark ? 'assets/images/logo.png' : 'assets/images/logo2.png',
              height: logoHeight,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            )
          : null,
      leadingWidth: 120,
      leading: onBack != null
          ? Padding(
              padding: const EdgeInsets.only(left: 8.0),
              child: TextButton.icon(
                onPressed: isLoading ? null : onBack,
                style: TextButton.styleFrom(
                  foregroundColor: foregroundColor,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: isLoading
                    ? SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: spinnerColor,
                        ),
                      )
                    : Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: foregroundColor,
                      ),
                label: Text(
                  backLabel,
                  style: TextStyle(
                    color: foregroundColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
