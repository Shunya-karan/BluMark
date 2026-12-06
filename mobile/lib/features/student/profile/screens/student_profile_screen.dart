import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/student_theme.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_information_card.dart';

class StudentProfileScreen extends ConsumerWidget {
  const StudentProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => StudentAsyncPage(
    value: ref.watch(profileProvider),
    onRefresh: () async => ref.invalidate(profileProvider),
    builder: (data) {
      final institution = studentMap(data['institution']);
      final enrollments = studentMaps(data['enrollments']);
      final schoolClass = enrollments.isEmpty
          ? <String, dynamic>{}
          : studentMap(enrollments.first['schoolClass']);
      return StudentPage(
        title: 'Profile',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProfileHeader(name: studentString(data['fullName'])),
            const SizedBox(height: 26),
            ProfileInformationCard(
              rows: {
                'Email': studentString(data['email']),
                'Phone': studentString(data['phone'], 'Not provided'),
                'Student number': studentString(
                  data['studentNumber'],
                  'Not available',
                ),
                'Institution': studentString(
                  institution['name'],
                  'Not available',
                ),
                'Class': studentString(schoolClass['name'], 'Not enrolled'),
                'Semester': studentString(
                  schoolClass['semester'],
                  'Not available',
                ),
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () => context.push('/student/settings'),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Help & support'),
              onTap: () => context.push('/student/help'),
            ),
            ListTile(
              leading: Icon(
                Icons.edit_rounded,
                color: StudentPalette.of(context).primary,
              ),
              title: const Text(
                'Edit profile',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/student/profile/edit'),
            ),
            ListTile(
              leading: const Icon(Icons.phone_android_rounded),
              title: const Text('Registered device'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/student/device'),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded),
              title: const Text('My subjects'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/student/subjects'),
            ),
            ListTile(
              leading: Icon(
                Icons.logout_rounded,
                color: StudentPalette.of(context).error,
              ),
              title: Text(
                'Sign out',
                style: TextStyle(
                  color: StudentPalette.of(context).error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Sign out?'),
                    content: const Text(
                      'You will need to sign in to access your account again.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) {
                  await ref.read(authProvider.notifier).logout();
                }
              },
            ),
          ],
        ),
      );
    },
  );
}
