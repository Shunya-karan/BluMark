import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

final _classHistoryProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, classId) {
      return ref
          .read(teacherRepositoryProvider)
          .getAttendanceHistory(limit: 25, classId: classId);
    });

class ClassDetailsScreen extends ConsumerWidget {
  const ClassDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final classId = GoRouterState.of(context).pathParameters['classId'] ?? '';

    final detailsAsync = ref.watch(teacherClassDetailsProvider(classId));
    final statsAsync = ref.watch(teacherClassStatisticsProvider(classId));
    final subjectsAsync = ref.watch(teacherClassSubjectsProvider(classId));
    final studentsAsync = ref.watch(teacherClassStudentsProvider(classId));
    final historyAsync = ref.watch(_classHistoryProvider(classId));

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          backgroundColor: palette.background,
          foregroundColor: palette.textPrimary,
          title: const Text('Class Workspace'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                ref.invalidate(teacherClassDetailsProvider(classId));
                ref.invalidate(teacherClassStatisticsProvider(classId));
                ref.invalidate(teacherClassSubjectsProvider(classId));
                ref.invalidate(teacherClassStudentsProvider(classId));
                ref.invalidate(_classHistoryProvider(classId));
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: isCompactPhone(context),
            tabAlignment: isCompactPhone(context)
                ? TabAlignment.start
                : TabAlignment.fill,
            labelColor: palette.primaryAction,
            unselectedLabelColor: palette.textSecondary,
            indicatorColor: palette.primaryAction,
            labelStyle: TeacherTypography.supporting.copyWith(
              fontWeight: FontWeight.w700,
            ),
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'Students'),
              Tab(text: 'Subjects'),
              Tab(text: 'Attendance'),
            ],
          ),
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: palette.canvasGradient),
          child: detailsAsync.when(
            data: (data) {
              final cls = data['class'] is Map
                  ? teacherMap(data['class'])
                  : (data['data'] is Map ? teacherMap(data['data']) : data);
              final className = teacherDisplayName(
                teacherString(cls['name'], 'Class'),
              );
              final division = teacherString(cls['division'] ?? cls['section']);
              final fullTitle = division.isNotEmpty
                  ? '$className ($division)'
                  : className;
              final academicYear = teacherString(cls['academicYear']);
              final semester = teacherInt(cls['semester']);
              final dept = teacherDisplayName(
                teacherString(teacherMap(cls['department'])['name']),
              );

              final stats = teacherMap(
                statsAsync.asData?.value['statistics'],
              );
              final subjectsList = teacherMaps(
                subjectsAsync.asData?.value['subjects'],
              );
              final firstClassSubjectId = subjectsList.isNotEmpty
                  ? teacherString(subjectsList.first['id'])
                  : '';

              return TabBarView(
                children: [
                  // TAB 1: OVERVIEW
                  ListView(
                    padding: pageInsets(context),
                    children: [
                      TeacherGradientCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fullTitle,
                              style: TeacherTypography.greetingTitle.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              [
                                if (academicYear.isNotEmpty) academicYear,
                                if (semester > 0) 'Semester $semester',
                                if (dept.isNotEmpty) dept,
                              ].join(' · '),
                              style: TeacherTypography.supporting.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      statsAsync.when(
                        data: (_) {
                          final att = teacherMap(stats['attendance']);
                          final totalRecords = teacherInt(att['totalRecords']);
                          final pct = teacherDouble(att['attendancePercentage']);
                          return Column(
                            children: [
                              ResponsiveTiles(
                                minWidth: 96,
                                children: [
                                  TeacherMetricCard(
                                    label: 'Students',
                                    value: '${teacherInt(stats['totalStudents'])}',
                                    icon: Icons.groups_rounded,
                                    accentColor: palette.info,
                                    tintColor: palette.blueTint,
                                    onTap: () => context.push(
                                      '/teacher/classes/$classId/students',
                                    ),
                                  ),
                                  TeacherMetricCard(
                                    label: 'Subjects',
                                    value: '${teacherInt(stats['totalSubjects'])}',
                                    icon: Icons.menu_book_rounded,
                                    accentColor: palette.primaryAction,
                                    tintColor: palette.tealTint,
                                  ),
                                  TeacherMetricCard(
                                    label: 'Sessions',
                                    value: '${teacherInt(stats['totalSessions'])}',
                                    icon: Icons.sensors_rounded,
                                    accentColor: palette.indigoAccent,
                                    tintColor: palette.indigoTint,
                                  ),
                                  TeacherMetricCard(
                                    label: 'Rate',
                                    value: totalRecords > 0
                                        ? '${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 1)}%'
                                        : '—',
                                    icon: Icons.analytics_outlined,
                                    accentColor: palette.success,
                                    tintColor: palette.greenTint,
                                    supporting: 'All sessions',
                                  ),
                                ],
                              ),
                              if (totalRecords > 0) ...[
                                const SizedBox(height: 14),
                                TeacherSurfaceCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Attendance records ($totalRecords)',
                                        style: TeacherTypography.cardHeading
                                            .copyWith(
                                              color: palette.textPrimary,
                                            ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          TeacherStatusBadge(
                                            label:
                                                'Present ${teacherInt(att['present'])}',
                                            foreground: palette.success,
                                            background: palette.greenTint,
                                          ),
                                          TeacherStatusBadge(
                                            label:
                                                'Late ${teacherInt(att['late'])}',
                                            foreground: palette.warning,
                                            background: palette.amberTint,
                                          ),
                                          TeacherStatusBadge(
                                            label:
                                                'Excused ${teacherInt(att['excused'])}',
                                            foreground: palette.info,
                                            background: palette.blueTint,
                                          ),
                                          TeacherStatusBadge(
                                            label:
                                                'Absent ${teacherInt(att['absent'])}',
                                            foreground: palette.error,
                                            background: palette.redTint,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                        loading: () => const TeacherSkeletonBox(height: 120),
                        error: (_, _) => const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 16),
                      const TeacherSectionHeading(title: 'Class actions'),
                      const SizedBox(height: 10),
                      TeacherSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () {
                          final uri = Uri(
                            path: '/teacher/attendance/create',
                            queryParameters: {
                              if (firstClassSubjectId.isNotEmpty)
                                'classSubjectId': firstClassSubjectId,
                            },
                          ).toString();
                          context.push(uri);
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: palette.tealTint,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.bluetooth_searching_rounded,
                                color: palette.primaryAction,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Start attendance session',
                                style: TeacherTypography.cardHeading.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TeacherSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () =>
                            context.push('/teacher/classes/$classId/students'),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: palette.blueTint,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.groups_rounded,
                                color: palette.info,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Open full student roster',
                                style: TeacherTypography.cardHeading.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TeacherSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => context.push(
                          '/teacher/attendance/history?classId=$classId',
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: palette.indigoTint,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.history_rounded,
                                color: palette.indigoAccent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'View class attendance history',
                                style: TeacherTypography.cardHeading.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TeacherSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => context.push(
                          '/teacher/materials?classId=$classId',
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: palette.greenTint,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                Icons.folder_copy_outlined,
                                color: palette.success,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Study materials for this class',
                                style: TeacherTypography.cardHeading.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // TAB 2: STUDENTS
                  studentsAsync.when(
                    data: (stData) {
                      final students = teacherMaps(
                        stData['students'] ?? stData['data'],
                      );
                      if (students.isEmpty) {
                        return Padding(
                          padding: pageInsets(context),
                          child: const Center(
                            child: TeacherEmptyState(
                              icon: Icons.people_outline_rounded,
                              title: 'No students enrolled',
                              message:
                                  'Students enrolled in this class will appear here.',
                            ),
                          ),
                        );
                      }
                      return ListView(
                        padding: pageInsets(context),
                        children: [
                          TeacherSectionHeading(
                            title: '${students.length} enrolled',
                            actionLabel: 'Search & filter',
                            onAction: () => context.push(
                              '/teacher/classes/$classId/students',
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final s in students) ...[
                            _StudentPreviewCard(
                              classId: classId,
                              student: s,
                              palette: palette,
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      );
                    },
                    loading: () => const TeacherListSkeleton(itemCount: 4),
                    error: (error, _) => Padding(
                      padding: pageInsets(context),
                      child: Center(
                        child: TeacherErrorState(
                          message: teacherFriendlyError(
                            error,
                            'Could not load students for this class.',
                          ),
                          onRetry: () => ref.invalidate(
                            teacherClassStudentsProvider(classId),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // TAB 3: SUBJECTS
                  subjectsAsync.when(
                    data: (_) {
                      if (subjectsList.isEmpty) {
                        return Padding(
                          padding: pageInsets(context),
                          child: const Center(
                            child: TeacherEmptyState(
                              icon: Icons.menu_book_outlined,
                              title: 'No assigned subjects',
                              message:
                                  'No subjects are assigned to you in this class.',
                            ),
                          ),
                        );
                      }
                      return ListView(
                        padding: pageInsets(context),
                        children: [
                          for (final item in subjectsList) ...[
                            _SubjectAssignmentCard(
                              item: item,
                              palette: palette,
                            ),
                            const SizedBox(height: 10),
                          ],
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
                            'Could not load class subjects.',
                          ),
                          onRetry: () => ref.invalidate(
                            teacherClassSubjectsProvider(classId),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // TAB 4: ATTENDANCE HISTORY
                  historyAsync.when(
                    data: (hist) {
                      final sessions = teacherMaps(
                        hist['sessions'] ?? hist['history'] ?? hist['data'],
                      );
                      if (sessions.isEmpty) {
                        return Padding(
                          padding: pageInsets(context),
                          child: Center(
                            child: TeacherEmptyState(
                              icon: Icons.history_rounded,
                              title: 'No sessions recorded yet',
                              message:
                                  'Attendance sessions for this class will appear here.',
                              actionLabel: 'Start attendance',
                              onAction: () => context.push(
                                '/teacher/attendance/create${firstClassSubjectId.isNotEmpty ? '?classSubjectId=$firstClassSubjectId' : ''}',
                              ),
                            ),
                          ),
                        );
                      }
                      return ListView(
                        padding: pageInsets(context),
                        children: [
                          for (final s in sessions) ...[
                            _ClassSessionCard(session: s, palette: palette),
                            const SizedBox(height: 10),
                          ],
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
                            'Could not load attendance history.',
                          ),
                          onRetry: () =>
                              ref.invalidate(_classHistoryProvider(classId)),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            loading: () => const TeacherListSkeleton(itemCount: 4),
            error: (error, _) => Padding(
              padding: pageInsets(context),
              child: Center(
                child: TeacherErrorState(
                  message: teacherFriendlyError(
                    error,
                    'Failed to load class details.',
                  ),
                  onRetry: () =>
                      ref.invalidate(teacherClassDetailsProvider(classId)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StudentPreviewCard extends StatelessWidget {
  const _StudentPreviewCard({
    required this.classId,
    required this.student,
    required this.palette,
  });

  final String classId;
  final Map<String, dynamic> student;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final studentId = teacherString(student['id']);
    final fullName = teacherDisplayName(
      teacherString(student['fullName'], 'Student'),
    );
    final studentNo = teacherString(
      teacherMap(student['studentDetails'])['studentNumber'],
      teacherString(student['studentNumber'], 'N/A'),
    );
    final email = teacherString(student['email']);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: studentId.isEmpty
          ? null
          : () => context.push('/teacher/classes/$classId/students/$studentId'),
      child: Row(
        children: [
          TeacherAvatar(name: fullName, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TeacherTypography.cardHeading.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    'ID: $studentNo',
                    if (email.isNotEmpty) email,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: palette.textSecondary),
        ],
      ),
    );
  }
}

class _SubjectAssignmentCard extends StatelessWidget {
  const _SubjectAssignmentCard({required this.item, required this.palette});

  final Map<String, dynamic> item;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final classSubjectId = teacherString(item['id']);
    final subject = teacherMap(item['subject']);
    final name = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final code = teacherString(subject['code']);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.tealTint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.menu_book_rounded,
                  color: palette.primaryAction,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TeacherTypography.cardHeading.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    if (code.isNotEmpty)
                      Text(
                        code,
                        style: TeacherTypography.supporting.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (classSubjectId.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => context.push(
                    '/teacher/attendance/create?classSubjectId=$classSubjectId',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(44, 38),
                  ),
                  icon: const Icon(Icons.bluetooth_searching_rounded, size: 16),
                  label: const Text('Start session'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push(
                    '/teacher/materials/upload?classSubjectId=$classSubjectId',
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 38),
                  ),
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: const Text('Upload material'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ClassSessionCard extends StatelessWidget {
  const _ClassSessionCard({required this.session, required this.palette});

  final Map<String, dynamic> session;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final id = teacherString(session['id']);
    final status = teacherString(session['status'], 'COMPLETED').toUpperCase();
    final subject = teacherMap(teacherMap(session['classSubject'])['subject']);
    final subjectName = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final recordsCount = teacherInt(teacherMap(session['_count'])['records']);

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: id.isEmpty
          ? null
          : () => context.push(
              status == 'ACTIVE'
                  ? '/teacher/attendance/active/$id'
                  : '/teacher/attendance/sessions/$id',
            ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subjectName,
                  style: TeacherTypography.cardHeading.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${teacherDate(session['startsAt'])} · ${teacherTime(session['startsAt'])} · $recordsCount records',
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TeacherStatusBadge.session(context, status, compact: true),
        ],
      ),
    );
  }
}
