import '../features/teacher/providers/teacher_recovery_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config/app_role.dart';
import '../core/theme/student_theme.dart';
import '../core/theme/teacher_theme.dart';
import '../core/widgets/phone_layout.dart';
import 'router.dart';

class BluMarkApp extends ConsumerWidget {
  const BluMarkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appRole = ref.watch(appRoleProvider);
    final isStudent = appRole == AppRole.student;
    if (!isStudent) ref.watch(teacherRecoveryProvider.notifier);
    final lightTheme = isStudent
        ? studentTheme(Brightness.light)
        : teacherTheme(Brightness.light);
    final darkTheme = isStudent
        ? studentTheme(Brightness.dark)
        : teacherTheme(Brightness.dark);
    final themeMode = isStudent
        ? ref.watch(studentThemeProvider)
        : ref.watch(teacherThemeProvider);
    final compactTeacher = !isStudent && isCompactPhone(context);

    ThemeData applyCompactTeacher(ThemeData base) {
      return base.copyWith(
        appBarTheme: base.appBarTheme.copyWith(
          titleSpacing: 12,
          titleTextStyle: base.textTheme.titleMedium?.copyWith(
            fontSize: 18,
            color: base.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        navigationBarTheme: base.navigationBarTheme.copyWith(
          labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 11)),
        ),
      );
    }

    return MaterialApp.router(
      title: appRole.appTitle,
      debugShowCheckedModeBanner: false,
      theme: compactTeacher ? applyCompactTeacher(lightTheme) : lightTheme,
      darkTheme: compactTeacher ? applyCompactTeacher(darkTheme) : darkTheme,
      themeMode: themeMode,
      builder: (context, child) {
        final overlayStyle = isStudent
            ? StudentPalette.of(context).systemOverlayStyle
            : TeacherPalette.of(context).systemOverlayStyle;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
      routerConfig: ref.watch(routerProvider),
    );
  }
}
