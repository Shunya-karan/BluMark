import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/app_metadata_service.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class TeacherSettingsScreen extends ConsumerStatefulWidget {
  const TeacherSettingsScreen({super.key});

  @override
  ConsumerState<TeacherSettingsScreen> createState() =>
      _TeacherSettingsScreenState();
}

class _TeacherSettingsScreenState extends ConsumerState<TeacherSettingsScreen> {
  bool _savingTheme = false;

  Future<void> _selectTheme(ThemeMode mode) async {
    if (_savingTheme) return;
    setState(() => _savingTheme = true);
    try {
      await ref.read(teacherThemeProvider.notifier).select(mode);
    } on Exception {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: 'Unable to save appearance preference.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final selectedMode = ref.watch(teacherThemeProvider);
    final appMeta = ref.watch(appMetadataProvider).asData?.value;

    return TeacherSubpageScaffold(
      title: 'Settings',
      subtitle: 'Appearance, security & application info',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          isCompactPhone(context) ? 14 : 16,
          12,
          isCompactPhone(context) ? 14 : 16,
          32,
        ),
        children: [
          const TeacherSectionHeading(
            title: 'Appearance',
            subtitle: 'Choose how BluMark Teacher looks on this device',
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final cols = constraints.maxWidth < 290 || scale > 1.4 ? 1 : 3;
              const spacing = 10.0;
              final cardWidth =
                  (constraints.maxWidth - spacing * (cols - 1)) / cols;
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
                        disabled: _savingTheme,
                        palette: palette,
                        onTap: () => _selectTheme(mode),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          const TeacherSectionHeading(title: 'Account & Security'),
          const SizedBox(height: 10),
          TeacherSurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.badge_outlined,
                  iconBg: palette.blueTint,
                  iconColor: palette.info,
                  title: 'Account information',
                  subtitle: 'Review your faculty ID, department & institution',
                  palette: palette,
                  onTap: () => _showAccountSheet(context, ref),
                ),
                const Divider(height: 1, indent: 64),
                _SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  iconBg: palette.indigoTint,
                  iconColor: palette.indigoAccent,
                  title: 'Change password',
                  subtitle: 'Update your sign-in password',
                  palette: palette,
                  onTap: () => context.push('/teacher/settings/password'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const TeacherSectionHeading(title: 'Support & Information'),
          const SizedBox(height: 10),
          TeacherSurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.help_outline_rounded,
                  iconBg: palette.amberTint,
                  iconColor: palette.warning,
                  title: 'Help centre',
                  subtitle: 'Guides, Bluetooth attendance & troubleshooting',
                  palette: palette,
                  onTap: () => context.push('/teacher/help'),
                ),
                const Divider(height: 1, indent: 64),
                _SettingsTile(
                  icon: Icons.bluetooth_searching_rounded,
                  iconBg: palette.tealTint,
                  iconColor: palette.primaryAction,
                  title: 'How BluMark Teacher works',
                  subtitle: 'Bluetooth session advertising & manual controls',
                  palette: palette,
                  onTap: () => _showHowItWorksSheet(context),
                ),
                const Divider(height: 1, indent: 64),
                _SettingsTile(
                  icon: Icons.info_outline_rounded,
                  iconBg: palette.blueTint,
                  iconColor: palette.info,
                  title: 'About BluMark',
                  subtitle: 'Portal information and build details',
                  palette: palette,
                  onTap: () => _showAboutSheet(context, appMeta),
                ),
                const Divider(height: 1, indent: 64),
                _SettingsTile(
                  icon: Icons.verified_outlined,
                  iconBg: palette.greenTint,
                  iconColor: palette.success,
                  title: 'App version',
                  subtitle: appMeta?.displayVersion ?? 'Loading version…',
                  palette: palette,
                  showChevron: false,
                  onTap: null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAccountSheet(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final profileData =
        ref.read(teacherProfileProvider).asData?.value ?? const {};
    final profile = profileData['profile'] is Map
        ? teacherMap(profileData['profile'])
        : profileData;
    final details = teacherMap(profile['teacherDetails']);
    final inst = teacherMap(profile['institution']);
    final user = ref.read(authProvider).user;

    final name = teacherDisplayName(
      teacherString(profile['fullName'], user?.fullName ?? 'Teacher'),
    );
    final email = teacherString(profile['email'], user?.email ?? '—');
    final empId = teacherString(
      profile['employeeId'],
      teacherString(details['employeeId'], '—'),
    );
    final dept = teacherDisplayName(
      teacherString(teacherMap(details['department'])['name'], '—'),
    );
    final instName = teacherDisplayName(teacherString(inst['name'], '—'));

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Account Summary',
                style: TeacherTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              _SheetLine('Full name', name, palette),
              _SheetLine('Email', email, palette),
              _SheetLine('Employee ID', empId, palette),
              _SheetLine('Department', dept, palette),
              _SheetLine('Institution', instName, palette),
            ],
          ),
        ),
      ),
    );
  }

  void _showHowItWorksSheet(BuildContext context) {
    final palette = TeacherPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How BluMark Teacher Works',
                style: TeacherTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '1. Start a session for an assigned class and subject with a preset duration.\n'
                '2. Your phone broadcasts a unique encrypted session code over Bluetooth LE (or you can run Teacher controls only).\n'
                '3. Nearby students with approved devices check in automatically and appear in your live roster with a BLE badge.\n'
                '4. Review, adjust Present/Absent/Late/Excused statuses, and tap Save Attendance or End Session when finished.',
                style: TeacherTypography.body.copyWith(
                  color: palette.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAboutSheet(BuildContext context, AppMetadata? meta) {
    final palette = TeacherPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 40,
                      height: 40,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BluMark Teacher',
                        style: TeacherTypography.sectionHeading.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        meta?.displayVersion ?? 'Version unavailable',
                        style: TeacherTypography.supporting.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'BluMark provides Bluetooth Low Energy attendance, live roster management, timetable scheduling, and study material sharing with institution-level isolation.',
                style: TeacherTypography.body.copyWith(
                  color: palette.textSecondary,
                  height: 1.45,
                ),
              ),
              if (meta != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Package: ${meta.packageName}',
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 12,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetLine extends StatelessWidget {
  const _SheetLine(this.label, this.value, this.palette);
  final String label;
  final String value;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TeacherTypography.supporting.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TeacherTypography.body.copyWith(
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.mode,
    required this.label,
    required this.selected,
    required this.disabled,
    required this.palette,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final bool selected;
  final bool disabled;
  final TeacherPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDarkPreview = mode == ThemeMode.dark;
    final isSystemPreview = mode == ThemeMode.system;

    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? palette.primaryAction : palette.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: isSystemPreview
                    ? const LinearGradient(
                        colors: [Color(0xFFEDF6F8), Color(0xFF0B1120)],
                        stops: [0.5, 0.5],
                      )
                    : null,
                color: isSystemPreview
                    ? null
                    : (isDarkPreview
                          ? const Color(0xFF0B1120)
                          : const Color(0xFFEDF6F8)),
                border: Border.all(color: palette.border),
              ),
              child: Center(
                child: Container(
                  width: 28,
                  height: 16,
                  decoration: BoxDecoration(
                    color: isDarkPreview
                        ? const Color(0xFF111E2E)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: const Color(0xFF21C2BC)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: palette.primaryAction,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.supporting.copyWith(
                      color: selected
                          ? palette.primaryAction
                          : palette.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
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
    required this.palette,
    required this.onTap,
    this.showChevron = true,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final TeacherPalette palette;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: TeacherTypography.cardHeading.copyWith(
          fontSize: 15,
          color: palette.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TeacherTypography.supporting.copyWith(
          fontSize: 12,
          color: palette.textSecondary,
        ),
      ),
      trailing: showChevron
          ? Icon(Icons.chevron_right_rounded, color: palette.textSecondary)
          : null,
    );
  }
}
