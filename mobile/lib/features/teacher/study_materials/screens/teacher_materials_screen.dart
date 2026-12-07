import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class TeacherMaterialsScreen extends ConsumerStatefulWidget {
  const TeacherMaterialsScreen({super.key});

  @override
  ConsumerState<TeacherMaterialsScreen> createState() =>
      _TeacherMaterialsScreenState();
}

class _TeacherMaterialsScreenState
    extends ConsumerState<TeacherMaterialsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _search = '';
  String? _selectedClassId;
  String? _selectedTypeFilter;
  bool _appliedQuery = false;
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  List<Map<String, dynamic>> _materials = const [];
  bool _hasNextPage = false;
  int _totalRecords = 0;
  String? _openingId;
  String? _deletingId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_appliedQuery) {
      _appliedQuery = true;
      final qClass = GoRouterState.of(context).uri.queryParameters['classId'];
      if (qClass != null && qClass.isNotEmpty) {
        _selectedClassId = qClass;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load(reset: true));
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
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
          .getStudyMaterials(
            page: reset ? 1 : _page + 1,
            limit: 20,
            search: _search,
            classId: _selectedClassId,
          );
      if (!mounted) return;
      final fetched = teacherMaps(data['materials'] ?? data['data']);
      final pagination = teacherMap(data['pagination']);
      setState(() {
        _materials = reset ? fetched : [..._materials, ...fetched];
        _page = reset ? 1 : _page + 1;
        _hasNextPage = pagination['hasNextPage'] == true;
        _totalRecords = teacherInt(pagination['totalRecords']);
        if (_totalRecords == 0) _totalRecords = _materials.length;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = teacherFriendlyError(e, 'Failed to load study materials.');
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _openMaterial(Map<String, dynamic> material) async {
    if (_openingId != null) return;
    final id = teacherString(material['id']);
    if (id.isEmpty) return;

    setState(() => _openingId = id);
    try {
      final data = await ref
          .read(teacherRepositoryProvider)
          .getStudyMaterialDownloadUrl(id);
      if (!mounted) return;
      final url = Uri.tryParse(teacherString(data['downloadUrl']));
      if (url == null ||
          !await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw StateError('Could not open the download link.');
      }
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(
            e,
            'Unable to open this study material.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }

  Future<void> _deleteMaterial(Map<String, dynamic> material) async {
    final id = teacherString(material['id']);
    final title = teacherString(material['title'], 'this study material');
    if (id.isEmpty || _deletingId != null) return;

    final confirmed = await showTeacherConfirmDialog(
      context,
      title: 'Delete Study Material?',
      message: 'Remove "$title"? Students will no longer be able to access it.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    setState(() => _deletingId = id);
    try {
      await ref.read(teacherRepositoryProvider).deleteStudyMaterial(id);
      ref.invalidate(teacherStudyMaterialsProvider);
      if (!mounted) return;
      setState(() {
        _materials = _materials
            .where((m) => teacherString(m['id']) != id)
            .toList();
        if (_totalRecords > 0) _totalRecords--;
      });
      showTeacherSnackBar(
        context,
        message: 'Study material deleted',
        isSuccess: true,
      );
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(e, 'Could not delete material.'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  Future<void> _goUpload({String? editId, Map<String, dynamic>? extra}) async {
    final route = editId != null
        ? '/teacher/materials/edit/$editId'
        : '/teacher/materials/upload';
    await context.push(route, extra: extra);
    if (mounted) {
      unawaited(_load(reset: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final classesAsync = ref.watch(teacherAssignedClassesProvider);
    final assignedClasses = teacherMaps(
      classesAsync.asData?.value['classes'] ??
          classesAsync.asData?.value['data'] ??
          classesAsync.asData?.value,
    ).map((item) {
      final inner = item['class'] ?? item['schoolClass'];
      return inner is Map ? Map<String, dynamic>.from(inner) : item;
    }).toList();

    final visibleMaterials = _selectedTypeFilter == null
        ? _materials
        : _materials.where((m) {
            final group = _typeGroup(teacherString(m['fileType']));
            return group == _selectedTypeFilter;
          }).toList();

    return TeacherSubpageScaffold(
      title: 'Study Materials',
      subtitle: _totalRecords > 0
          ? '$_totalRecords uploaded ${_totalRecords == 1 ? 'file' : 'files'}'
          : null,
      actions: [
        IconButton(
          tooltip: 'Upload material',
          onPressed: () => _goUpload(),
          icon: const Icon(Icons.upload_file_rounded),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _goUpload(),
        backgroundColor: palette.primaryAction,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Upload'),
      ),
      body: RefreshIndicator(
        color: palette.primaryAction,
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isCompactPhone(context) ? 14 : 16,
            10,
            isCompactPhone(context) ? 14 : 16,
            88,
          ),
          children: [
            TeacherSearchField(
              controller: _searchController,
              hintText: 'Search title or description…',
              value: _search,
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), () {
                  if (!mounted) return;
                  setState(() => _search = value.trim());
                  unawaited(_load(reset: true));
                });
              },
            ),
            if (assignedClasses.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    TeacherFilterChip(
                      label: 'All classes',
                      selected: _selectedClassId == null,
                      onTap: () {
                        setState(() => _selectedClassId = null);
                        unawaited(_load(reset: true));
                      },
                    ),
                    for (final cls in assignedClasses) ...[
                      const SizedBox(width: 8),
                      TeacherFilterChip(
                        label: _classLabel(cls),
                        selected:
                            teacherString(cls['id']) == _selectedClassId,
                        onTap: () {
                          setState(
                            () => _selectedClassId = teacherString(cls['id']),
                          );
                          unawaited(_load(reset: true));
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in const [
                    (null, 'All formats'),
                    ('PDF', 'PDF'),
                    ('DOCS', 'Docs & Slides'),
                    ('IMAGE', 'Images'),
                  ]) ...[
                    TeacherFilterChip(
                      label: entry.$2,
                      selected: _selectedTypeFilter == entry.$1,
                      onTap: () =>
                          setState(() => _selectedTypeFilter = entry.$1),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Column(
                children: [
                  TeacherSkeletonBox(height: 108),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 108),
                  SizedBox(height: 10),
                  TeacherSkeletonBox(height: 108),
                ],
              )
            else if (_error != null)
              TeacherErrorState(
                message: _error!,
                onRetry: () => _load(reset: true),
              )
            else if (visibleMaterials.isEmpty)
              TeacherEmptyState(
                icon: Icons.folder_open_rounded,
                title: 'No study materials found',
                message: _search.isNotEmpty ||
                        _selectedClassId != null ||
                        _selectedTypeFilter != null
                    ? 'Try adjusting your search or filter selections.'
                    : 'Upload PDFs, slides, documents, or images for your classes.',
                actionLabel: 'Upload material',
                onAction: () => _goUpload(),
              )
            else ...[
              for (final material in visibleMaterials) ...[
                _MaterialCard(
                  material: material,
                  opening: _openingId == teacherString(material['id']),
                  deleting: _deletingId == teacherString(material['id']),
                  palette: palette,
                  onOpen: () => _openMaterial(material),
                  onEdit: () => _goUpload(
                    editId: teacherString(material['id']),
                    extra: material,
                  ),
                  onDelete: () => _deleteMaterial(material),
                ),
                const SizedBox(height: 12),
              ],
              if (_hasNextPage)
                OutlinedButton(
                  onPressed: _loadingMore ? null : () => _load(reset: false),
                  child: _loadingMore
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Load more materials'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _classLabel(Map<String, dynamic> cls) {
    final name = teacherDisplayName(teacherString(cls['name'], 'Class'));
    final div = teacherString(cls['division'] ?? cls['section']);
    return div.isNotEmpty ? '$name ($div)' : name;
  }

  static String _typeGroup(String rawType) {
    final upper = rawType.toUpperCase();
    if (upper.contains('PDF')) return 'PDF';
    if (upper.contains('JPG') ||
        upper.contains('JPEG') ||
        upper.contains('PNG') ||
        upper.contains('IMAGE')) {
      return 'IMAGE';
    }
    return 'DOCS';
  }
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({
    required this.material,
    required this.opening,
    required this.deleting,
    required this.palette,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> material;
  final bool opening;
  final bool deleting;
  final TeacherPalette palette;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final title = teacherString(material['title'], 'Document');
    final description = teacherString(material['description']);
    final fileType = _shortFileType(teacherString(material['fileType']));
    final cs = teacherMap(material['classSubject']);
    final subject = teacherMap(cs['subject'] ?? material['subject']);
    final schoolClass = teacherMap(cs['schoolClass']);

    final subjectName = teacherDisplayName(teacherString(subject['name']));
    final className = teacherDisplayName(teacherString(schoolClass['name']));
    final division = teacherString(schoolClass['division']);
    final classLabel = division.isNotEmpty && className.isNotEmpty
        ? '$className ($division)'
        : className;

    final (icon, accent, tint) = switch (fileType) {
      'PDF' => (Icons.picture_as_pdf_rounded, palette.error, palette.redTint),
      'PPT' || 'PPTX' => (
        Icons.slideshow_rounded,
        palette.warning,
        palette.amberTint,
      ),
      'JPG' || 'JPEG' || 'PNG' => (
        Icons.image_outlined,
        palette.info,
        palette.blueTint,
      ),
      _ => (
        Icons.description_outlined,
        palette.indigoAccent,
        palette.indigoTint,
      ),
    };

    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TeacherTypography.cardHeading.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (fileType.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          TeacherStatusBadge(
                            label: fileType,
                            foreground: accent,
                            background: tint,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    if (subjectName.isNotEmpty || classLabel.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (subjectName.isNotEmpty) subjectName,
                          if (classLabel.isNotEmpty) classLabel,
                        ].join(' · '),
                        style: TeacherTypography.supporting.copyWith(
                          color: palette.primaryAction,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TeacherTypography.body.copyWith(
                fontSize: 13.5,
                color: palette.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                teacherDate(material['createdAt']),
                style: TeacherTypography.supporting.copyWith(
                  fontSize: 12,
                  color: palette.textMuted,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Edit material',
                onPressed: opening || deleting ? null : onEdit,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Delete material',
                onPressed: opening || deleting ? null : onDelete,
                icon: deleting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.error,
                        ),
                      )
                    : Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: palette.error,
                      ),
              ),
              const SizedBox(width: 4),
              FilledButton.tonalIcon(
                onPressed: opening || deleting ? null : onOpen,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.tealTint,
                  foregroundColor: palette.primaryAction,
                  minimumSize: const Size(44, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: opening
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.primaryAction,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: Text(opening ? 'Opening…' : 'Open'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _shortFileType(String raw) {
    final upper = raw.trim().toUpperCase();
    if (upper.isEmpty) return '';
    if (upper.contains('PDF')) return 'PDF';
    if (upper.contains('WORDPROCESSINGML') || upper.contains('DOCX')) {
      return 'DOCX';
    }
    if (upper.contains('MSWORD') || upper == 'DOC') return 'DOC';
    if (upper.contains('PRESENTATIONML') || upper.contains('PPTX')) {
      return 'PPTX';
    }
    if (upper.contains('POWERPOINT') || upper == 'PPT') return 'PPT';
    if (upper.contains('JPEG') || upper.contains('JPG')) return 'JPG';
    if (upper.contains('PNG')) return 'PNG';
    return upper.length > 8 ? upper.split('/').last : upper;
  }
}
