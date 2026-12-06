import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app.dart';
import 'core/config/app_role.dart';
import 'core/theme/student_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appearance = await loadStudentTheme();
  runApp(
    ProviderScope(
      overrides: [
        appRoleProvider.overrideWithValue(AppRole.student),
        initialStudentTheme.overrideWithValue(appearance),
      ],
      child: const BluMarkApp(),
    ),
  );
}
