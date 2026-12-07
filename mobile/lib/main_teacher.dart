import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app.dart';
import 'core/config/app_role.dart';
import 'core/theme/teacher_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appearance = await loadTeacherTheme();
  runApp(
    ProviderScope(
      overrides: [
        appRoleProvider.overrideWithValue(AppRole.teacher),
        initialTeacherTheme.overrideWithValue(appearance),
      ],
      child: const BluMarkApp(),
    ),
  );
}
