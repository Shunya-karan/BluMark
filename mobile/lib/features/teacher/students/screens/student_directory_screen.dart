import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class StudentDirectoryScreen extends ConsumerStatefulWidget {
  const StudentDirectoryScreen({super.key});

  @override
  ConsumerState<StudentDirectoryScreen> createState() =>
      _StudentDirectoryScreenState();
}

class _StudentDirectoryScreenState
    extends ConsumerState<StudentDirectoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String? _selectedClassId;
  String _search = '';
  String _enrollmentStatus = 'active';
  int _page = 1;
  bool _loadingRoster = false;
  bool _loadingMore = false;
  String? _rosterError;
  List<Map<String, dynamic>> _students = const [];
  bool _hasNextPage = false;
  int _totalRecords = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchStudents(String classId, {required bool reset}) async {
    if (classId.isEmpty) return;
    if (reset) {
      setState(() {
        _loadingRoster = true;
        _rosterError = null;
        _page = 1;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final data = await ref
          .read(teacherRepositoryProvider)
          .getClassStudentsDirectory(
            classId,
            page: reset ? 1 : _page + 1,
            limit: 20,
            search: _search,
            enrollmentStatus: _enrollmentStatus,
          );
      if (!mounted) return;
      final fetched = teacherMaps(data['students'] ?? data['data']);
      final pagination = teacherMap(data['pagination']);
      setState(() {
        _students = reset ? fetched : [..._students, ...fetched];
        _page = reset ? 1 : _page + 1;
        _hasNextPage = pagination['hasNextPage'] == true;
        _totalRecords = teacherInt(pagination['totalRecords']);
        if (_totalRecords == 0) _totalRecords = _students.length;
        _loadingRoster = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rosterError = teacherFriendlyError(e, 'Could not load students.');
        _loadingRoster = false;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final classesAsync = ref.watch(teacherAssignedClassesProvider);

    return TeacherSubpageScaffold(
      title: 'Student Directory',
      subtitle: 'Search enrolled students by class',
      body: classesAsync.when(
        data: (data) {
          final rawList = data['classes'] ?? data['data'] ?? data;
          final classes = teacherMaps(rawList).map((item) {
            final inner = item['class'] ?? item['schoolClass'];
            return inner is Map ? Map<String, dynamic>.from(inner) : item;
          }).toList();

          if (classes.isEmpty) {
            return Padding(
              padding: pageInsets(context),
              child: const Center(
                child: TeacherEmptyState(
                  icon: Icons.badge_outlined,
                  title: 'No classes assigned',
                  message:
                      'You need at least one assigned class to browse enrolled students.',
                ),
              ),
            );
          }

          final effectiveClassId =
              _selectedClassId != null &&
                  classes.any((c) => teacherString(c['id']) == _selectedClassId)
              ? _selectedClassId!
              : teacherString(classes.first['id']);

          if (_selectedClassId != effectiveClassId) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() => _selectedClassId = effectiveClassId);
              unawaited(_fetchStudents(effectiveClassId, reset: true));
            });
          }

          return RefreshIndicator(
            color: palette.primaryAction,
            onRefresh: () => _fetchStudents(effectiveClassId, reset: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isCompactPhone(context) ? 14 : 16,
                10,
                isCompactPhone(context) ? 14 : 16,
                24,
              ),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final cls in classes) ...[
                        TeacherFilterChip(
                          label: _classLabel(cls),
                          selected: teacherString(cls['id']) == effectiveClassId,
                          onTap: () {
                            final id = teacherString(cls['id']);
                            setState(() => _selectedClassId = id);
                            unawaited(_fetchStudents(id, reset: true));
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TeacherSearchField(
                  controller: _searchController,
                  hintText: 'Search student name, ID, or email…',
                  value: _search,
                  onChanged: (value) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 300), () {
                      if (!mounted) return;
                      setState(() => _search = value.trim());
                      unawaited(_fetchStudents(effectiveClassId, reset: true));
                    });
                  },
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in const [
                        ('active', 'Active'),
                        ('inactive', 'Inactive'),
                        ('all', 'All'),
                      ]) ...[
                        TeacherFilterChip(
                          label: entry.$2,
                          selected: _enrollmentStatus == entry.$1,
                          onTap: () {
                            setState(() => _enrollmentStatus = entry.$1);
                            unawaited(
                              _fetchStudents(effectiveClassId, reset: true),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (!_loadingRoster && _rosterError == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      '$_totalRecords ${_totalRecords == 1 ? 'student' : 'students'}',
                      style: TeacherTypography.supporting.copyWith(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (_loadingRoster)
                  const Column(
                    children: [
                      TeacherSkeletonBox(height: 76),
                      SizedBox(height: 10),
                      TeacherSkeletonBox(height: 76),
                      SizedBox(height: 10),
                      TeacherSkeletonBox(height: 76),
                    ],
                  )
                else if (_rosterError != null)
                  TeacherErrorState(
                    message: _rosterError!,
                    onRetry: () =>
                        _fetchStudents(effectiveClassId, reset: true),
                  )
                else if (_students.isEmpty)
                  const TeacherEmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No matching students',
                    message:
                        'Try changing the class selection, search query, or enrollment filter.',
                  )
                else ...[
                  for (final student in _students) ...[
                    TeacherSurfaceCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () {
                        final id = teacherString(student['id']);
                        if (id.isNotEmpty) {
                          context.push(
                            '/teacher/classes/$effectiveClassId/students/$id',
                          );
                        }
                      },
                      child: Row(
                        children: [
                          TeacherAvatar(
                            name: teacherDisplayName(
                              teacherString(student['fullName'], 'Student'),
                            ),
                            radius: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  teacherDisplayName(
                                    teacherString(
                                      student['fullName'],
                                      'Student',
                                    ),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TeacherTypography.cardHeading.copyWith(
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'ID: ${teacherString(teacherMap(student['studentDetails'])['studentNumber'], teacherString(student['studentNumber'], 'N/A'))}',
                                  style: TeacherTypography.supporting.copyWith(
                                    fontSize: 12,
                                    color: palette.primaryAction,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (teacherString(student['email']).isNotEmpty)
                                  Text(
                                    teacherString(student['email']),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TeacherTypography.supporting
                                        .copyWith(
                                          fontSize: 12,
                                          color: palette.textSecondary,
                                        ),
                                  ),
                              ],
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
                  ],
                  if (_hasNextPage)
                    OutlinedButton(
                      onPressed: _loadingMore
                          ? null
                          : () => _fetchStudents(
                              effectiveClassId,
                              reset: false,
                            ),
                      child: _loadingMore
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Load more students'),
                    ),
                ],
              ],
            ),
          );
        },
        loading: () => const TeacherListSkeleton(itemCount: 4),
        error: (error, _) => Padding(
          padding: pageInsets(context),
          child: Center(
            child: TeacherErrorState(
              message: teacherFriendlyError(
                error,
                'Could not load assigned classes.',
              ),
              onRetry: () => ref.invalidate(teacherAssignedClassesProvider),
            ),
          ),
        ),
      ),
    );
  }

  String _classLabel(Map<String, dynamic> cls) {
    final name = teacherDisplayName(teacherString(cls['name'], 'Class'));
    final div = teacherString(cls['division'] ?? cls['section']);
    return div.isNotEmpty ? '$name ($div)' : name;
  }
}
