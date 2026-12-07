import 'package:flutter/material.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';

class _HelpEntry {
  const _HelpEntry({
    required this.category,
    required this.title,
    required this.summary,
    required this.steps,
    required this.icon,
  });

  final String category;
  final String title;
  final String summary;
  final List<String> steps;
  final IconData icon;
}

class TeacherHelpScreen extends StatefulWidget {
  const TeacherHelpScreen({super.key});

  @override
  State<TeacherHelpScreen> createState() => _TeacherHelpScreenState();
}

class _TeacherHelpScreenState extends State<TeacherHelpScreen> {
  String _query = '';
  String _category = 'All';

  static const _categories = [
    'All',
    'Attendance & BLE',
    'Materials & Classes',
    'Account',
    'Troubleshooting',
  ];

  static const _entries = <_HelpEntry>[
    _HelpEntry(
      category: 'Attendance & BLE',
      title: 'Starting a live attendance session',
      summary: 'Create a class session from Dashboard, Attendance, or Timetable.',
      steps: [
        'Open Start attendance (or tap Start attendance on any Timetable slot).',
        'Select your assigned Class, Subject, Duration (15 to 240 minutes), and Attendance Mode.',
        'Verify Bluetooth readiness if using Bluetooth + teacher controls, then tap Start Session.',
      ],
      icon: Icons.play_circle_outline_rounded,
    ),
    _HelpEntry(
      category: 'Attendance & BLE',
      title: 'How Bluetooth LE session advertising works',
      summary: 'Only genuine native advertising shows active radar rings.',
      steps: [
        'Once the session opens, BluMark requests Nearby Devices / Bluetooth permissions and starts GATT + BLE advertising.',
        'Concentric turquoise radar rings animate only after Android confirms onStartSuccess.',
        'You can navigate to other tabs and return anytime using the Resume live session banner without interrupting Bluetooth.',
      ],
      icon: Icons.bluetooth_searching_rounded,
    ),
    _HelpEntry(
      category: 'Attendance & BLE',
      title: 'Sharing the session code',
      summary: 'Students verify proximity and match the active session code.',
      steps: [
        'The full session code (for example, TYCS2026558321) appears in the teal card on the Live Control screen.',
        'Tap the Copy button next to the code if you want to share or announce it.',
      ],
      icon: Icons.qr_code_rounded,
    ),
    _HelpEntry(
      category: 'Attendance & BLE',
      title: 'Manual, Late, and Excused marking',
      summary: 'Override or update individual students before or after saving.',
      steps: [
        'Tap the P / A quick button on any student row to toggle Present or Absent.',
        'Tap the menu icon on a student row to mark Late or Excused.',
        'Students remain Unmarked until marked by Bluetooth or by you — unmarked students are never falsely shown as Absent before saving.',
      ],
      icon: Icons.edit_note_rounded,
    ),
    _HelpEntry(
      category: 'Attendance & BLE',
      title: 'Saving attendance and ending a session',
      summary: 'Save pending selections or end the session cleanly.',
      steps: [
        'Tap Save Attendance to commit queued Bluetooth check-ins and manual edits to the server.',
        'Tap End or End Session when class finishes. If roster capture is enabled, remaining unmarked students are marked absent automatically after confirmation.',
        'Stopping or ending a session immediately stops Bluetooth advertising.',
      ],
      icon: Icons.stop_circle_outlined,
    ),
    _HelpEntry(
      category: 'Attendance & BLE',
      title: 'Reviewing history and correcting past records',
      summary: 'Inspect conducted sessions and add notes to corrections.',
      steps: [
        'Open Attendance History from the Dashboard or Attendance tab, and filter by Class or Session Status.',
        'Open any session to view breakdown counts and edit individual records with an optional note.',
      ],
      icon: Icons.history_rounded,
    ),
    _HelpEntry(
      category: 'Materials & Classes',
      title: 'Navigating Classes and the Student Directory',
      summary: 'View class stats, subjects, and enrolled students.',
      steps: [
        'Open My Classes to filter assigned classes by semester or department.',
        'Tap any class for Overview, Students, Subjects, and class Attendance tabs.',
        'Use Student Directory to search students by name, email, or student number across your classes.',
      ],
      icon: Icons.groups_outlined,
    ),
    _HelpEntry(
      category: 'Materials & Classes',
      title: 'Using the Weekly Timetable',
      summary: 'Browse Mon–Sun periods and launch attendance in one tap.',
      steps: [
        'Switch between days in the horizontal Mon–Sun strip or jump across weeks.',
        'Current and upcoming classes for today are highlighted automatically.',
        'Tap Start attendance on any slot to pre-fill that class and subject.',
      ],
      icon: Icons.calendar_month_outlined,
    ),
    _HelpEntry(
      category: 'Materials & Classes',
      title: 'Uploading, editing, and deleting Study Materials',
      summary: 'Supported formats: PDF, DOC, DOCX, PPT, PPTX, JPG, PNG (max 30 MB).',
      steps: [
        'Open Study Materials and tap Upload.',
        'Choose your target Class and Subject, enter a title and optional description, and pick a file up to 30 MB.',
        'You can edit titles/descriptions, replace files, open downloads, or delete materials anytime.',
      ],
      icon: Icons.folder_copy_outlined,
    ),
    _HelpEntry(
      category: 'Account',
      title: 'Institution announcements & notifications',
      summary: 'Filter unread alerts and view full institution messages.',
      steps: [
        'Tap the bell icon on the Dashboard to open Notifications.',
        'Switch between All and Unread to focus on new announcements.',
      ],
      icon: Icons.notifications_none_rounded,
    ),
    _HelpEntry(
      category: 'Account',
      title: 'Appearance, profile & password security',
      summary: 'Switch Light/Dark theme or update your password.',
      steps: [
        'Open Profile → Settings to switch between Light (Ocean Turquoise), Dark (Midnight Ocean), or System theme.',
        'Use Edit profile to update your display name or phone number, or Change password to update your login credentials.',
      ],
      icon: Icons.settings_outlined,
    ),
    // 7 Troubleshooting guides
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Bluetooth permission denied',
      summary: 'Android requires Bluetooth / Nearby Devices permission to advertise.',
      steps: [
        'Tap Grant permission on the Bluetooth card inside Start Attendance or Live Control.',
        'If previously denied permanently, enable Nearby Devices permission in Android App Settings.',
      ],
      icon: Icons.security_rounded,
    ),
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Bluetooth turned off or advertising failed',
      summary: 'Check device Bluetooth state and retry broadcast.',
      steps: [
        'Turn Bluetooth on from Quick Settings or tap Bluetooth settings on the control card.',
        'Tap Retry Bluetooth. If hardware BLE advertising is unavailable on the device, manual controls remain fully usable.',
      ],
      icon: Icons.bluetooth_disabled_rounded,
    ),
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Student check-in rejected or not appearing via BLE',
      summary: 'Only students with approved devices enrolled in that class are accepted.',
      steps: [
        'Confirm the student is enrolled in the active class and has an institution-approved device.',
        'Ensure the student is within Bluetooth range and not using a pending/unapproved device.',
        'You can always mark the student manually in the roster.',
      ],
      icon: Icons.phonelink_erase_rounded,
    ),
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Active session conflict when starting a new session',
      summary: 'Only one live attendance session can run at a time.',
      steps: [
        'Use the Resume live session banner on Dashboard or Attendance to return to your running session.',
        'Save attendance and tap End Session before creating a new session.',
      ],
      icon: Icons.warning_amber_rounded,
    ),
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Session expired automatically',
      summary: 'Sessions expire on the server when their configured duration elapses.',
      steps: [
        'Bluetooth advertising stops automatically at expiry.',
        'Open the session in Attendance History to review or correct attendance records.',
      ],
      icon: Icons.timer_off_outlined,
    ),
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Study material upload rejected (format or size)',
      summary: 'Verify file extension and 30 MB file size ceiling.',
      steps: [
        'Only PDF, DOC, DOCX, PPT, PPTX, JPG, and PNG files are accepted.',
        'Compress files larger than 30 MB before uploading.',
      ],
      icon: Icons.upload_file_outlined,
    ),
    _HelpEntry(
      category: 'Troubleshooting',
      title: 'Network timeout or session token expired',
      summary: 'Recover safely without losing clarity.',
      steps: [
        'Check your internet connection and tap Retry.',
        'If your login session expired, sign in again with your teacher credentials.',
      ],
      icon: Icons.cloud_off_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final q = _query.trim().toLowerCase();
    final filtered = _entries.where((e) {
      final matchesCat = _category == 'All' || e.category == _category;
      final matchesQuery =
          q.isEmpty ||
          e.title.toLowerCase().contains(q) ||
          e.summary.toLowerCase().contains(q) ||
          e.steps.any((s) => s.toLowerCase().contains(q));
      return matchesCat && matchesQuery;
    }).toList();

    return TeacherSubpageScaffold(
      title: 'Teacher Help Centre',
      subtitle: 'Guides & troubleshooting',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          isCompactPhone(context) ? 14 : 16,
          10,
          isCompactPhone(context) ? 14 : 16,
          28,
        ),
        children: [
          TeacherSearchField(
            hintText: 'Search Bluetooth, materials, attendance…',
            value: _query,
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in _categories) ...[
                  TeacherFilterChip(
                    label: cat,
                    selected: _category == cat,
                    onTap: () => setState(() => _category = cat),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            TeacherEmptyState(
              icon: Icons.search_off_rounded,
              title: 'No matching help articles',
              message: 'Try a different keyword or reset the category filter.',
              actionLabel: 'Reset filters',
              onAction: () => setState(() {
                _query = '';
                _category = 'All';
              }),
            )
          else
            for (final entry in filtered) ...[
              _HelpAccordionCard(entry: entry, palette: palette),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _HelpAccordionCard extends StatelessWidget {
  const _HelpAccordionCard({required this.entry, required this.palette});

  final _HelpEntry entry;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    return TeacherSurfaceCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: entry.category == 'Troubleshooting'
                  ? palette.amberTint
                  : palette.tealTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              entry.icon,
              size: 20,
              color: entry.category == 'Troubleshooting'
                  ? palette.warning
                  : palette.primaryAction,
            ),
          ),
          title: Text(
            entry.title,
            style: TeacherTypography.cardHeading.copyWith(
              fontSize: 15,
              color: palette.textPrimary,
            ),
          ),
          subtitle: Text(
            entry.summary,
            style: TeacherTypography.supporting.copyWith(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          children: [
            for (var i = 0; i < entry.steps.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i + 1}.',
                    style: TeacherTypography.supporting.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.primaryAction,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.steps[i],
                      style: TeacherTypography.body.copyWith(
                        fontSize: 13.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (i < entry.steps.length - 1) const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}
