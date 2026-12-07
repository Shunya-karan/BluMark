import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class ClassStudentsScreen extends ConsumerStatefulWidget {
  const ClassStudentsScreen({super.key, this.classIdOverride});

  final String? classIdOverride;

  @override
  ConsumerState<ClassStudentsScreen> createState() =>
      _ClassStudentsScreenState();
}

class _ClassStudentsScreenState extends ConsumerState<ClassStudentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _search = '';
  String _enrollmentStatus = 'active';
  String _sortBy = 'fullName';
  String _sortOrder = 'asc';
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  Map<String, dynamic> _schoolClass = const {};
  List<Map<String, dynamic>> _students = const [];
  bool _hasNextPage = false;
  int _totalRecords = 0;

  String get _classId =>
      widget.classIdOverride ??
      GoRouterState.of(context).pathParameters['classId'] ??
      '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load(reset: true));
    });
  }

  @override
  void didUpdateWidget(covariant ClassStudentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classIdOverride != widget.classIdOverride) {
      unawaited(_load(reset: true));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    final classId = _classId;
    if (classId.isEmpty) return;

    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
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
            sortBy: _sortBy,
            sortOrder: _sortOrder,
          );
      if (!mounted) return;
      final fetched = teacherMaps(data['students'] ?? data['data']);
      final pagination = teacherMap(data['pagination']);
      setState(() {
        _schoolClass = teacherMap(data['class']);
        _students = reset ? fetched : [..._students, ...fetched];
        _page = reset ? 1 : _page + 1;
        _hasNextPage = pagination['hasNextPage'] == true;
        _totalRecords = teacherInt(pagination['totalRecords']);
        if (_totalRecords == 0) _totalRecords = _students.length;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = teacherFriendlyError(e, 'Failed to load enrolled students.');
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() => _search = value.trim());
      unawaited(_load(reset: true));
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final className = teacherDisplayName(
      teacherString(_schoolClass['name']),
    );
    final division = teacherString(_schoolClass['division']);
    final subtitle = className.isNotEmpty
        ? (division.isNotEmpty ? '$className ($division)' : className)
        : null;

    return TeacherSubpageScaffold(
      title: 'Enrolled Students',
      subtitle: subtitle,
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Sort students',
          icon: const Icon(Icons.sort_rounded),
          onSelected: (value) {
            setState(() {
              switch (value) {
                case 'name_asc':
                  _sortBy = 'fullName';
                  _sortOrder = 'asc';
                  break;
                case 'name_desc':
                  _sortBy = 'fullName';
                  _sortOrder = 'desc';
                  break;
                case 'enrolled_desc':
                  _sortBy = 'enrolledAt';
                  _sortOrder = 'desc';
                  break;
              }
            });
            unawaited(_load(reset: true));
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'name_asc', child: Text('Name (A – Z)')),
            PopupMenuItem(value: 'name_desc', child: Text('Name (Z – A)')),
            PopupMenuItem(
              value: 'enrolled_desc',
              child: Text('Recently enrolled'),
            ),
          ],
        ),
      ],
      body: RefreshIndicator(
        color: palette.primaryAction,
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isCompactPhone(context) ? 14 : 16,
            10,
            isCompactPhone(context) ? 14 : 16,
            24,
          ),
          children: [
            TeacherSearchField(
              controller: _searchController,
              hintText: 'Search by name, email, or student ID…',
              value: _search,
              onChanged: _onSearchChanged,
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  TeacherFilterChip(
                    label: 'Active',
                    selected: _enrollmentStatus == 'active',
                    onTap: () {
                      setState(() => _enrollmentStatus = 'active');
                      unawaited(_load(reset: true));
                    },
                  ),
                  const SizedBox(width: 8),
                  TeacherFilterChip(
                    label: 'Inactive',
                    selected: _enrollmentStatus == 'inactive',
                    onTap: () {
                      setState(() => _enrollmentStatus = 'inactive');
                      unawaited(_load(reset: true));
                    },
                  ),
                  const SizedBox(width: 8),
                  TeacherFilterChip(
                    label: 'All',
                    selected: _enrollmentStatus == 'all',
                    onTap: () {
                      setState(() => _enrollmentStatus = 'all');
                      unawaited(_load(reset: true));
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (!_loading && _error == null)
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
            if (_loading)
              const Column(
                children: [
                  TeacherSkeletonBox(height: 76),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 76),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 76),
                ],
              )
            else if (_error != null)
              TeacherErrorState(
                message: _error!,
                onRetry: () => _load(reset: true),
              )
            else if (_students.isEmpty)
              const TeacherEmptyState(
                icon: Icons.people_outline_rounded,
                title: 'No matching students',
                message:
                    'No students match the current search or enrollment filter.',
              )
            else ...[
              for (final student in _students) ...[
                _DirectoryStudentCard(
                  classId: _classId,
                  student: student,
                  palette: palette,
                ),
                const SizedBox(height: 10),
              ],
              if (_hasNextPage)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton(
                    onPressed: _loadingMore ? null : () => _load(reset: false),
                    child: _loadingMore
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Load more students'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DirectoryStudentCard extends StatelessWidget {
  const _DirectoryStudentCard({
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
    final enrolledActive = student['enrollmentActive'] != false;

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: studentId.isEmpty
          ? null
          : () => context.push('/teacher/classes/$classId/students/$studentId'),
      child: Row(
        children: [
          TeacherAvatar(name: fullName, radius: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TeacherTypography.cardHeading.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    if (!enrolledActive)
                      TeacherStatusBadge(
                        label: 'Inactive',
                        foreground: palette.neutralAccent,
                        background: palette.neutralTint,
                        compact: true,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Student ID: $studentNo',
                  style: TeacherTypography.supporting.copyWith(
                    fontSize: 12.5,
                    color: palette.primaryAction,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: palette.textSecondary),
        ],
      ),
    );
  }
}
