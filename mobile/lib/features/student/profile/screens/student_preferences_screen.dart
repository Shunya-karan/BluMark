import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class StudentPreferencesScreen extends ConsumerStatefulWidget {
  const StudentPreferencesScreen({super.key});

  @override
  ConsumerState<StudentPreferencesScreen> createState() =>
      _StudentPreferencesState();
}

class _StudentPreferencesState extends ConsumerState<StudentPreferencesScreen> {
  bool _saving = false;

  Future<void> _select(ThemeMode? mode) async {
    if (mode == null || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(studentThemeProvider.notifier).select(mode);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to save the appearance setting.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => StudentPage(
    title: 'Settings',
    showBack: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StudentSectionTitle(title: 'Appearance'),
        DropdownButtonFormField<ThemeMode>(
          initialValue: ref.watch(studentThemeProvider),
          decoration: const InputDecoration(labelText: 'Theme'),
          onChanged: _saving ? null : _select,
          items: const [
            DropdownMenuItem(
              value: ThemeMode.system,
              child: Text('Follow system'),
            ),
            DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
            DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
          ],
        ),
        const SizedBox(height: studentSpacing),
        const StudentSectionTitle(title: 'Account and help'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Change password'),
            onTap: () => context.push('/student/settings/password'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.phone_android),
            title: const Text('Registered device'),
            onTap: () => context.push('/student/device'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.help_outline),
            title: const Text('Help centre'),
            onTap: () => context.push('/student/help'),
          ),
        ),
      ],
    ),
  );
}

class StudentHelpScreen extends StatefulWidget {
  const StudentHelpScreen({super.key});

  @override
  State<StudentHelpScreen> createState() => _StudentHelpState();
}

class _StudentHelpState extends State<StudentHelpScreen> {
  String _query = '';
  static const _articles = [
    (
      'Getting started',
      'Sign in with the email provided to your institution. If you received a temporary password, change it when prompted. Use Forgot password on the sign-in screen if you need a reset link.',
    ),
    (
      'Register or replace your phone',
      'Follow the device setup prompts after signing in. Your institution administrator reviews the registration. If you change phones, follow the replacement prompts and wait for approval. Contact your institution if your request is rejected.',
    ),
    (
      'Find nearby attendance sessions',
      'Open Nearby. Enable Bluetooth and grant the requested permissions. Some Android versions also require Location services for discovery. Start scanning and use the class session code to find the matching session.',
    ),
    (
      'Check whether attendance was saved',
      'With a valid sign-in and approved device, nearby Bluetooth check-in can work without mobile data. The teacher app needs internet access to sync the roster. Review Attendance after the teacher saves the session.',
    ),
    (
      'No nearby sessions',
      'Confirm your teacher started a session and that Bluetooth and any required permissions are enabled. Move closer to the teacher, check the code and scan again.',
    ),
    (
      'Timetable, subjects and study materials',
      'Use Timetable to see your weekly classes. Open My subjects or Study materials from Home. Opening study materials requires an internet connection. If a file fails to open, retry from the materials list.',
    ),
    (
      'Notifications',
      'Open Notifications from Home. Opening an unread notification marks it as read. Use Mark all read to clear unread items.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final matches = _articles.where(
      (article) => '${article.$1} ${article.$2}'.toLowerCase().contains(_query),
    );
    return StudentPage(
      title: 'Help & support',
      showBack: true,
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Search help',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: studentSpacing),
          if (matches.isEmpty)
            const StudentEmptyCard(
              icon: Icons.search_off,
              title: 'No matching articles',
              message: 'Try a different search term.',
            ),
          for (final (title, answer) in matches)
            Card(
              child: ExpansionTile(
                title: Text(title),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(answer)],
              ),
            ),
        ],
      ),
    );
  }
}
