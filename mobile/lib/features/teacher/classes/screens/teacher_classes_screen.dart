import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_bottom_navigation.dart';
import '../../presentation/widgets/teacher_navigation_drawer.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class TeacherClassesScreen extends ConsumerStatefulWidget {
  const TeacherClassesScreen({super.key});

  @override
  ConsumerState<TeacherClassesScreen> createState() =>
      _TeacherClassesScreenState();
}

class _TeacherClassesScreenState extends ConsumerState<TeacherClassesScreen> {
  String _searchQuery = '';
  String? _selectedDepartment;
  int? _selectedSemester;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final classesAsync = ref.watch(teacherAssignedClassesProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text(
          'My Classes',
          style: TeacherTypography.largePageTitle.copyWith(
            fontSize: 22,
            color: palette.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Student directory',
            onPressed: () => context.push('/teacher/students'),
            icon: const Icon(Icons.badge_outlined),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: RefreshIndicator(
          color: palette.primaryAction,
          onRefresh: () async {
            ref.invalidate(teacherAssignedClassesProvider);
          },
          child: classesAsync.when(
            data: (data) {
              final rawList = data['classes'] ?? data['data'] ?? data;
              final allClasses = teacherMaps(rawList).map((item) {
                final inner = item['class'] ?? item['schoolClass'];
                return inner is Map
                    ? Map<String, dynamic>.from(inner)
                    : item;
              }).toList();

              if (allClasses.isEmpty) {
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: pageInsets(context),
                  children: const [
                    TeacherResumeSessionBanner(),
                    TeacherEmptyState(
                      icon: Icons.class_outlined,
                      title: 'No classes assigned',
                      message:
                          'Assigned classes and subjects will appear here once configured by your institution.',
                    ),
                  ],
                );
              }

              final departments = <String>{};
              final semesters = <int>{};
              for (final cls in allClasses) {
                final dept = teacherDisplayName(
                  teacherString(teacherMap(cls['department'])['name']),
                );
                if (dept.isNotEmpty) departments.add(dept);
                final sem = teacherInt(cls['semester']);
                if (sem > 0) semesters.add(sem);
              }

              final sortedSemesters = semesters.toList()..sort();
              final sortedDepts = departments.toList()..sort();

              final filtered = allClasses.where((cls) {
                final name = teacherString(cls['name']).toLowerCase();
                final div = teacherString(
                  cls['division'] ?? cls['section'],
                ).toLowerCase();
                final year = teacherString(cls['academicYear']).toLowerCase();
                final dept = teacherDisplayName(
                  teacherString(teacherMap(cls['department'])['name']),
                );
                final sem = teacherInt(cls['semester']);

                final q = _searchQuery.trim().toLowerCase();
                final matchesQuery =
                    q.isEmpty ||
                    name.contains(q) ||
                    div.contains(q) ||
                    year.contains(q) ||
                    dept.toLowerCase().contains(q);
                final matchesDept =
                    _selectedDepartment == null || dept == _selectedDepartment;
                final matchesSem =
                    _selectedSemester == null || sem == _selectedSemester;
                return matchesQuery && matchesDept && matchesSem;
              }).toList();

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  isCompactPhone(context) ? 14 : 16,
                  10,
                  isCompactPhone(context) ? 14 : 16,
                  24,
                ),
                children: [
                  const TeacherResumeSessionBanner(),
                  TeacherSearchField(
                    hintText: 'Search class, division, or department…',
                    value: _searchQuery,
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  if (sortedDepts.length > 1 || sortedSemesters.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          TeacherFilterChip(
                            label: 'All (${allClasses.length})',
                            selected:
                                _selectedDepartment == null &&
                                _selectedSemester == null,
                            onTap: () => setState(() {
                              _selectedDepartment = null;
                              _selectedSemester = null;
                            }),
                          ),
                          for (final sem in sortedSemesters) ...[
                            const SizedBox(width: 8),
                            TeacherFilterChip(
                              label: 'Sem $sem',
                              selected: _selectedSemester == sem,
                              onTap: () => setState(() {
                                _selectedSemester =
                                    _selectedSemester == sem ? null : sem;
                              }),
                            ),
                          ],
                          for (final dept in sortedDepts) ...[
                            const SizedBox(width: 8),
                            TeacherFilterChip(
                              label: dept,
                              selected: _selectedDepartment == dept,
                              onTap: () => setState(() {
                                _selectedDepartment =
                                    _selectedDepartment == dept ? null : dept;
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TeacherSectionHeading(
                    title: '${filtered.length} assigned '
                        '${filtered.length == 1 ? 'class' : 'classes'}',
                    actionLabel: 'Student directory',
                    onAction: () => context.push('/teacher/students'),
                  ),
                  const SizedBox(height: 10),
                  if (filtered.isEmpty)
                    TeacherEmptyState(
                      icon: Icons.filter_list_off_rounded,
                      title: 'No matching classes',
                      message:
                          'Try clearing your search or semester/department filters.',
                      actionLabel: 'Clear filters',
                      onAction: () => setState(() {
                        _searchQuery = '';
                        _selectedDepartment = null;
                        _selectedSemester = null;
                      }),
                    )
                  else
                    for (var i = 0; i < filtered.length; i++) ...[
                      _ClassCard(cls: filtered[i], palette: palette),
                      if (i < filtered.length - 1) const SizedBox(height: 12),
                    ],
                ],
              );
            },
            loading: () => const TeacherListSkeleton(itemCount: 4),
            error: (error, _) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pageInsets(context),
              children: [
                TeacherErrorState(
                  message: teacherFriendlyError(
                    error,
                    'Failed to load your assigned classes.',
                  ),
                  onRetry: () => ref.invalidate(teacherAssignedClassesProvider),
                ),
              ],
            ),
          ),
        ),
      ),
      endDrawer: const TeacherNavigationDrawer(),
      bottomNavigationBar: const TeacherBottomNavigation(currentIndex: 1),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.cls, required this.palette});

  final Map<String, dynamic> cls;
  final TeacherPalette palette;

  @override
  Widget build(BuildContext context) {
    final classId = teacherString(cls['id'] ?? cls['classId']);
    final className = teacherDisplayName(teacherString(cls['name'], 'Class'));
    final division = teacherString(cls['division'] ?? cls['section']);
    final academicYear = teacherString(cls['academicYear']);
    final semester = teacherInt(cls['semester']);
    final dept = teacherDisplayName(
      teacherString(teacherMap(cls['department'])['name']),
    );

    final title = division.isNotEmpty ? '$className ($division)' : className;

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(16),
      onTap: classId.isEmpty
          ? null
          : () => context.push('/teacher/classes/$classId'),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: palette.tealTint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.class_rounded,
              color: palette.primaryAction,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TeacherTypography.cardHeading.copyWith(
                    fontSize: 16,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (academicYear.isNotEmpty)
                      TeacherStatusBadge(
                        label: academicYear,
                        foreground: palette.info,
                        background: palette.blueTint,
                        compact: true,
                      ),
                    if (semester > 0)
                      TeacherStatusBadge(
                        label: 'Sem $semester',
                        foreground: palette.primaryAction,
                        background: palette.tealTint,
                        compact: true,
                      ),
                    if (dept.isNotEmpty)
                      TeacherStatusBadge(
                        label: dept,
                        foreground: palette.neutralAccent,
                        background: palette.neutralTint,
                        compact: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: palette.textSecondary,
          ),
        ],
      ),
    );
  }
}
