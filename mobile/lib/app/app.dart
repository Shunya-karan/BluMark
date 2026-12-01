import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config/app_role.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/phone_layout.dart';
import 'router.dart';

class BluMarkApp extends ConsumerWidget {
  const BluMarkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appRole = ref.watch(appRoleProvider);
    final theme = AppTheme.lightTheme;
    final compactTeacher =
        appRole == AppRole.teacher && isCompactPhone(context);
    return MaterialApp.router(
      title: appRole.appTitle,
      debugShowCheckedModeBanner: false,
      theme: compactTeacher
          ? theme.copyWith(
              appBarTheme: theme.appBarTheme.copyWith(
                titleSpacing: 12,
                titleTextStyle: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              navigationBarTheme: theme.navigationBarTheme.copyWith(
                labelTextStyle: const WidgetStatePropertyAll(
                  TextStyle(fontSize: 11),
                ),
              ),
            )
          : theme,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
