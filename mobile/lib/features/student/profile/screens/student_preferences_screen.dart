import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/app_metadata_service.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import 'student_profile_screen.dart';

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
        showStudentSnackBar(
          context,
          message: 'Unable to save the appearance setting.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final selectedMode = ref.watch(studentThemeProvider);
    final appMeta = ref.watch(appMetadataProvider).asData?.value;

    return StudentPage(
      title: 'Settings',
      subtitle: 'Preferences & application info',
      showBack: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StudentSectionTitle(
            title: 'Appearance',
            subtitle: 'Choose how BluMark looks on this device',
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final columns = constraints.maxWidth < 290 || scale > 1.4 ? 1 : 3;
              const spacing = 10.0;
              final cardWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final (mode, label) in const [
                    (ThemeMode.light, 'Light'),
                    (ThemeMode.dark, 'Dark'),
                    (ThemeMode.system, 'System'),
                  ])
                    SizedBox(
                      width: cardWidth,
                      child: _ThemePreviewCard(
                        mode: mode,
                        label: label,
                        selected: selectedMode == mode,
                        disabled: _saving,
                        onTap: () => _select(mode),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const StudentSectionTitle(title: 'Account and security'),
          _SettingsGroupCard(
            children: [
              _SettingsTile(
                icon: Icons.badge_outlined,
                iconBg: palette.lightBlue,
                iconColor: palette.blueAccent,
                title: 'Account information',
                subtitle: 'Review your name, student number and enrollment',
                onTap: () => _showAccountSummarySheet(context, ref),
              ),
              _SettingsTile(
                icon: Icons.lock_outline_rounded,
                iconBg: palette.lavender,
                iconColor: palette.indigoAccent,
                title: 'Change password',
                subtitle: 'Update your sign-in password',
                onTap: () => context.push('/student/settings/password'),
              ),
              _SettingsTile(
                icon: Icons.phone_android_rounded,
                iconBg: palette.lightTeal,
                iconColor: palette.teal,
                title: 'Registered device',
                subtitle: 'Check approval or request a replacement',
                onTap: () => context.push('/student/device'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const StudentSectionTitle(title: 'Support and information'),
          _SettingsGroupCard(
            children: [
              _SettingsTile(
                icon: Icons.help_outline_rounded,
                iconBg: palette.amber,
                iconColor: palette.warning,
                title: 'Help centre',
                subtitle: 'FAQs, Bluetooth attendance & troubleshooting',
                onTap: () => context.push('/student/help'),
              ),
              _SettingsTile(
                icon: Icons.bluetooth_searching_rounded,
                iconBg: palette.secondarySurface,
                iconColor: palette.primary,
                title: 'How BluMark works',
                subtitle: 'Understand nearby Bluetooth attendance check-in',
                onTap: () => _showHowItWorksSheet(context),
              ),
              _SettingsTile(
                icon: Icons.info_outline_rounded,
                iconBg: palette.lightBlue,
                iconColor: palette.info,
                title: 'About BluMark',
                subtitle: 'Application details and build information',
                onTap: () => showAboutBluMarkSheet(context, ref),
              ),
              _SettingsTile(
                icon: Icons.verified_outlined,
                iconBg: palette.green,
                iconColor: palette.success,
                title: 'App version',
                subtitle: appMeta?.displayVersion ?? 'Loading version…',
                showChevron: false,
                onTap: null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static void _showAccountSummarySheet(BuildContext context, WidgetRef ref) {
    final palette = StudentPalette.of(context);
    final profile = ref.read(profileProvider).asData?.value ?? const {};
    final institution = studentMap(profile['institution']);
    final enrollments = studentMaps(profile['enrollments']);
    final schoolClass = enrollments.isEmpty
        ? const <String, dynamic>{}
        : studentMap(enrollments.first['schoolClass']);

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Account information',
              style: StudentTypography.sectionHeading.copyWith(
                fontSize: 20,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            _SummaryLine(
              label: 'Student',
              value: studentDisplayName(
                studentString(profile['fullName'], 'Unavailable'),
              ),
            ),
            _SummaryLine(
              label: 'Email',
              value: studentString(profile['email'], 'Unavailable'),
            ),
            _SummaryLine(
              label: 'Student number',
              value: studentString(profile['studentNumber'], 'Unavailable'),
            ),
            _SummaryLine(
              label: 'Class',
              value: studentDisplayName(
                studentString(schoolClass['name'], 'Not enrolled'),
              ),
            ),
            _SummaryLine(
              label: 'Institution',
              value: studentDisplayName(
                studentString(institution['name'], 'Unavailable'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  static void _showHowItWorksSheet(BuildContext context) {
    final palette = StudentPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'How BluMark works',
              style: StudentTypography.sectionHeading.copyWith(
                fontSize: 20,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            const _StepRow(
              step: '1',
              title: 'Approved device',
              description:
                  'Register your phone once and wait for institution administrator approval.',
            ),
            const SizedBox(height: 10),
            const _StepRow(
              step: '2',
              title: 'Nearby Bluetooth discovery',
              description:
                  'Open Nearby while in class, enable Bluetooth, and scan for your teacher’s active session code.',
            ),
            const SizedBox(height: 10),
            const _StepRow(
              step: '3',
              title: 'Send & verify later',
              description:
                  'Tap Mark Attendance to send your request. Your attendance record appears after your teacher saves the session.',
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: StudentTypography.secondaryInfo.copyWith(
              color: palette.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: StudentTypography.body.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.title,
    required this.description,
  });

  final String step;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: palette.secondarySurface,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              step,
              style: StudentTypography.secondaryInfo.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: StudentTypography.cardTitle.copyWith(
                  fontSize: 14.5,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: StudentTypography.body.copyWith(
                  fontSize: 13,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.mode,
    required this.label,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Semantics(
      selected: selected,
      button: true,
      label: '$label theme',
      child: StudentSurfaceCard(
        padding: const EdgeInsets.all(10),
        radius: 16,
        borderColor: selected ? palette.teal : palette.border,
        color: selected
            ? palette.secondarySurface.withValues(
                alpha: palette.dark ? 0.55 : 0.45,
              )
            : palette.surface,
        onTap: disabled ? null : onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 64,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: palette.border.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: switch (mode) {
                  ThemeMode.light => const _MiniPhonePreview(dark: false),
                  ThemeMode.dark => const _MiniPhonePreview(dark: true),
                  ThemeMode.system => const Row(
                    children: [
                      Expanded(child: _MiniPhonePreview(dark: false)),
                      Expanded(child: _MiniPhonePreview(dark: true)),
                    ],
                  ),
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StudentTypography.cardTitle.copyWith(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? palette.primary : palette.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: selected ? palette.teal : palette.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniPhonePreview extends StatelessWidget {
  const _MiniPhonePreview({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? const Color(0xff0b1120) : const Color(0xffedf6f8);
    final card = dark ? const Color(0xff131e30) : Colors.white;
    final headerStart = dark
        ? const Color(0xff103d48)
        : const Color(0xff075985);
    final line = dark ? const Color(0xff334155) : const Color(0xffcbd5e1);

    return Container(
      color: bg,
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 14,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [headerStart, studentSignature],
              ),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 5),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 5,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 5,
                    width: 22,
                    decoration: BoxDecoration(
                      color: studentSignature,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return StudentSurfaceCard(
      padding: EdgeInsets.zero,
      radius: 18,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              const Divider(height: 1, indent: 60, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showChevron = true,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: StudentTypography.cardTitle.copyWith(
                    fontSize: 15,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: StudentTypography.secondaryInfo.copyWith(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (showChevron) ...[
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.textMuted,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

class StudentHelpScreen extends StatefulWidget {
  const StudentHelpScreen({super.key});

  @override
  State<StudentHelpScreen> createState() => _StudentHelpState();
}

class _StudentHelpState extends State<StudentHelpScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _topic = 'All';

  static const _topics = [
    'All',
    'Getting started',
    'Bluetooth',
    'Device',
    'Academics',
    'Troubleshooting',
  ];

  static const _articles = [
    (
      'Getting started',
      Icons.rocket_launch_outlined,
      'Getting started with BluMark',
      'Sign in using the email address registered with your institution. If you were issued a temporary password, you will be prompted to create a strong new password on first sign-in. Use Forgot password on the sign-in screen if you need reset instructions.',
    ),
    (
      'Bluetooth',
      Icons.bluetooth_searching_rounded,
      'How to mark attendance via Bluetooth',
      '1. Open the Nearby tab from the bottom navigation bar.\n2. Confirm Bluetooth (and Location on older Android versions) is turned on.\n3. Tap Start scanning while inside the classroom.\n4. Enter or locate your teacher’s session code and tap Mark Attendance.\n5. Once sent, check the Attendance tab after your teacher saves the session.',
    ),
    (
      'Bluetooth',
      Icons.wifi_off_rounded,
      'Does Bluetooth check-in work without mobile data?',
      'With an active sign-in and an approved device, nearby Bluetooth discovery and sending your attendance request to the teacher’s phone work over Bluetooth Low Energy without student mobile data. The teacher device syncs the finalized session roster online.',
    ),
    (
      'Device',
      Icons.phonelink_lock_outlined,
      'Registering or replacing your phone',
      'Each student account is linked to one approved phone for attendance integrity. Follow the device registration prompt after signing in and wait for administrator approval. If you switch phones, submit a replacement request with a short reason under Profile → Registered device.',
    ),
    (
      'Academics',
      Icons.analytics_outlined,
      'How attendance rate is calculated',
      'Your overall and subject-wise attendance rates count completed or expired sessions for your enrolled classes. Sessions recorded as Present, Late, or Excused count toward attended sessions.',
    ),
    (
      'Academics',
      Icons.calendar_month_outlined,
      'Timetable, subjects & study materials',
      'Use Timetable to browse your weekly class schedule by day. Open My subjects or Study materials from Home to view course teachers and download shared files. Study material downloads require an active internet connection.',
    ),
    (
      'Academics',
      Icons.notifications_none_rounded,
      'Managing inbox notifications',
      'Tap the bell icon on Home to open your notification inbox. Filter between All and Unread, tap any message to read it in full and mark it read, or tap Mark all as read.',
    ),
    (
      'Troubleshooting',
      Icons.search_off_rounded,
      'No nearby sessions found when scanning',
      'Make sure your teacher has started an active session and that Bluetooth and any required permissions are enabled. On Android 11 and earlier, Location services must also be turned on for BLE scanning. Move closer to your teacher, verify the session code, and tap refresh.',
    ),
    (
      'Troubleshooting',
      Icons.file_download_off_outlined,
      'Study material fails to open',
      'Study materials open via short-lived secure links that require an active internet connection. Return to Study materials, refresh the list, and tap Open again.',
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final matches = _articles.where((article) {
      final matchesTopic = _topic == 'All' || article.$1 == _topic;
      if (!matchesTopic) return false;
      if (_query.isEmpty) return true;
      return '${article.$1} ${article.$3} ${article.$4}'
          .toLowerCase()
          .contains(_query);
    }).toList();

    return StudentPage(
      title: 'Help centre',
      subtitle: 'Guides & frequently asked questions',
      showBack: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search help articles',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final topic in _topics) ...[
                  ChoiceChip(
                    label: Text(topic),
                    selected: _topic == topic,
                    onSelected: (_) => setState(() => _topic = topic),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (matches.isEmpty)
            StudentEmptyCard(
              icon: Icons.search_off_rounded,
              title: 'No matching articles',
              message: 'Try a different keyword or select All topics.',
              actionLabel: 'Reset search',
              onAction: () {
                _searchController.clear();
                setState(() {
                  _query = '';
                  _topic = 'All';
                });
              },
            )
          else
            for (final (category, icon, title, answer) in matches)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StudentSurfaceCard(
                  padding: EdgeInsets.zero,
                  radius: 16,
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        16,
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: palette.secondarySurface.withValues(
                            alpha: palette.dark ? 0.65 : 0.6,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 19, color: palette.primary),
                      ),
                      title: Text(
                        title,
                        style: StudentTypography.cardTitle.copyWith(
                          fontSize: 14.5,
                          color: palette.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        category,
                        style: StudentTypography.secondaryInfo.copyWith(
                          fontSize: 11.5,
                          color: palette.teal,
                        ),
                      ),
                      children: [
                        Text(
                          answer,
                          style: StudentTypography.body.copyWith(
                            color: palette.textSecondary,
                            fontSize: 13.5,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
