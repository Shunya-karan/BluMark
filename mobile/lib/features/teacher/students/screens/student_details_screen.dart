import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class StudentDetailsScreen extends ConsumerWidget {
  const StudentDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final params = GoRouterState.of(context).pathParameters;
    final classId = params['classId'] ?? '';
    final studentId = params['studentId'] ?? '';

    final detailsAsync = ref.watch(
      teacherClassStudentDetailsProvider((
        classId: classId,
        studentId: studentId,
      )),
    );

    return TeacherSubpageScaffold(
      title: 'Student Profile',
      body: detailsAsync.when(
        data: (data) {
          final cls = teacherMap(data['class']);
          final student = teacherMap(data['student']);
          final details = teacherMap(student['studentDetails']);

          final fullName = teacherDisplayName(
            teacherString(student['fullName'], 'Student'),
          );
          final studentNumber = teacherString(
            details['studentNumber'],
            'Not assigned',
          );
          final email = teacherString(student['email']);
          final phone = teacherString(student['phone']);
          final enrolledAt = data['enrolledAt'];
          final attendance = teacherMap(data['attendance']);
          final subjects = teacherMaps(attendance['subjects']);
          final history = teacherMaps(attendance['history']);

          final className = teacherDisplayName(
            teacherString(cls['name'], 'Class'),
          );
          final division = teacherString(cls['division']);
          final academicYear = teacherString(cls['academicYear']);
          final semester = teacherInt(cls['semester']);
          final department = teacherDisplayName(
            teacherString(teacherMap(cls['department'])['name']),
          );

          return ListView(
            padding: pageInsets(context),
            children: [
              TeacherGradientCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    TeacherAvatar(
                      name: fullName,
                      radius: 34,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      foregroundColor: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      fullName,
                      textAlign: TextAlign.center,
                      style: TeacherTypography.greetingTitle.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Student ID: $studentNumber',
                        style: TeacherTypography.supporting.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attendance in your subjects',
                      style: TeacherTypography.sectionHeading,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      attendance['attendancePercentage'] == null
                          ? 'No completed sessions yet'
                          : "${attendance['attendancePercentage']}% attended · ${attendance['attendedSessions']} of ${attendance['totalSessions']} sessions",
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(
                          "Present: ${teacherInt(attendance['presentSessions'])}",
                        ),
                        Text(
                          "Absent: ${teacherInt(attendance['absentSessions'])}",
                        ),
                        Text("Late: ${teacherInt(attendance['lateSessions'])}"),
                        Text(
                          "Excused: ${teacherInt(attendance['excusedSessions'])}",
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Present, late and excused count as attended. Completed and expired sessions are included.',
                    ),
                    for (final item in subjects)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          teacherString(teacherMap(item['subject'])['name']),
                        ),
                        subtitle: Text(
                          "${item['attendedSessions']} of ${item['totalSessions']} sessions",
                        ),
                        trailing: Text("${item['attendancePercentage']}%"),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attendance history',
                      style: TeacherTypography.sectionHeading,
                    ),
                    if (history.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text('No attendance sessions recorded yet.'),
                      ),
                    for (final entry in history)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          teacherString(
                            teacherMap(entry['subject'])['name'],
                            'Subject',
                          ),
                        ),
                        subtitle: Text(
                          "${teacherDate(entry['startsAt'])} · ${teacherTime(entry['startsAt'])}",
                        ),
                        trailing: Text(
                          teacherString(entry['status'], 'Unknown'),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Academic Enrollment',
                      style: TeacherTypography.sectionHeading.copyWith(
                        fontSize: 16,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.class_outlined,
                      label: 'Class',
                      value: division.isNotEmpty
                          ? '$className ($division)'
                          : className,
                      palette: palette,
                    ),
                    if (department.isNotEmpty)
                      _DetailRow(
                        icon: Icons.account_balance_outlined,
                        label: 'Department',
                        value: department,
                        palette: palette,
                      ),
                    if (academicYear.isNotEmpty)
                      _DetailRow(
                        icon: Icons.date_range_outlined,
                        label: 'Academic year',
                        value: academicYear,
                        palette: palette,
                      ),
                    if (semester > 0)
                      _DetailRow(
                        icon: Icons.layers_outlined,
                        label: 'Semester',
                        value: 'Semester $semester',
                        palette: palette,
                      ),
                    _DetailRow(
                      icon: Icons.event_available_outlined,
                      label: 'Enrolled on',
                      value: teacherDate(enrolledAt),
                      palette: palette,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Authorized Contact',
                      style: TeacherTypography.sectionHeading.copyWith(
                        fontSize: 16,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _CopyableContactRow(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: email.isEmpty ? 'Not provided' : email,
                      copyable: email.isNotEmpty,
                      palette: palette,
                    ),
                    _CopyableContactRow(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: phone.isEmpty ? 'Not provided' : phone,
                      copyable: phone.isNotEmpty,
                      palette: palette,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TeacherSurfaceCard(
                padding: const EdgeInsets.all(14),
                color: palette.blueTint,
                borderColor: palette.info.withValues(alpha: 0.3),
                elevated: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: palette.info,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Session-by-session attendance records for this class can be inspected and corrected in Attendance History.',
                        style: TeacherTypography.supporting.copyWith(
                          color: palette.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => context.push(
                  '/teacher/attendance/history?classId=$classId',
                ),
                icon: const Icon(Icons.history_rounded),
                label: const Text('View class attendance history'),
              ),
            ],
          );
        },
        loading: () => const TeacherListSkeleton(itemCount: 3),
        error: (error, _) => Padding(
          padding: pageInsets(context),
          child: Center(
            child: TeacherErrorState(
              message: teacherFriendlyError(
                error,
                'Could not load student details.',
              ),
              onRetry: () => ref.invalidate(
                teacherClassStudentDetailsProvider((
                  classId: classId,
                  studentId: studentId,
                )),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final TeacherPalette palette;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: palette.primaryAction),
              const SizedBox(width: 10),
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
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}

class _CopyableContactRow extends StatelessWidget {
  const _CopyableContactRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.copyable,
    required this.palette,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool copyable;
  final TeacherPalette palette;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: palette.primaryAction),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TeacherTypography.supporting.copyWith(
                        fontSize: 11.5,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TeacherTypography.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (copyable)
                IconButton(
                  tooltip: 'Copy $label',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: value));
                    if (context.mounted) {
                      showTeacherSnackBar(
                        context,
                        message: '$label copied',
                        isSuccess: true,
                      );
                    }
                  },
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: palette.primaryAction,
                  ),
                ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}
