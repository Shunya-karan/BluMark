import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/file_picker_service.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../../../core/widgets/phone_layout.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

class UploadMaterialScreen extends ConsumerStatefulWidget {
  const UploadMaterialScreen({super.key, this.materialId});

  final String? materialId;

  @override
  ConsumerState<UploadMaterialScreen> createState() =>
      _UploadMaterialScreenState();
}

class _UploadMaterialScreenState extends ConsumerState<UploadMaterialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _selectedClassId;
  String? _selectedClassSubjectId;
  PickedStudyFile? _pickedFile;
  bool _submitting = false;
  double _uploadProgress = 0;
  bool _initialized = false;
  bool _loadingExisting = false;
  String? _existingError;
  Map<String, dynamic>? _existingMaterial;

  bool get _isEdit =>
      widget.materialId != null && widget.materialId!.isNotEmpty;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final state = GoRouterState.of(context);
    final queryCsId = state.uri.queryParameters['classSubjectId'];
    if (queryCsId != null && queryCsId.isNotEmpty) {
      _selectedClassSubjectId = queryCsId;
    }

    if (_isEdit) {
      if (state.extra is Map) {
        _applyExisting(Map<String, dynamic>.from(state.extra as Map));
      } else {
        unawaited(_fetchExisting(widget.materialId!));
      }
    }
  }

  void _applyExisting(Map<String, dynamic> material) {
    _existingMaterial = material;
    _titleController.text = teacherString(material['title']);
    _descriptionController.text = teacherString(material['description']);
  }

  Future<void> _fetchExisting(String id) async {
    setState(() {
      _loadingExisting = true;
      _existingError = null;
    });
    try {
      final data = await ref
          .read(teacherRepositoryProvider)
          .getStudyMaterialDetails(id);
      if (!mounted) return;
      final material = data['material'] is Map
          ? teacherMap(data['material'])
          : data;
      _applyExisting(material);
      setState(() => _loadingExisting = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _existingError = teacherFriendlyError(
          e,
          'Could not load study material details.',
        );
        _loadingExisting = false;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final picked = await ref
          .read(filePickerServiceProvider)
          .pickStudyMaterial();
      if (picked == null || !mounted) return;

      if (picked.size > FilePickerService.maxStudyMaterialBytes) {
        showTeacherSnackBar(
          context,
          message: 'File exceeds the 30 MB limit (${picked.readableSize}).',
          isError: true,
        );
        return;
      }

      final ext = picked.extension;
      if (ext.isNotEmpty &&
          !FilePickerService.allowedExtensions.contains(ext)) {
        showTeacherSnackBar(
          context,
          message:
              'Unsupported file format ($ext). Allowed: ${FilePickerService.allowedExtensions.join(', ')}.',
          isError: true,
        );
        return;
      }

      setState(() => _pickedFile = picked);
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(e, 'Could not pick file.'),
          isError: true,
        );
      }
    }
  }

  Future<void> _submit(String? selectedAssignmentId) async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_isEdit && _pickedFile == null) {
      showTeacherSnackBar(
        context,
        message: 'Please select a file to upload.',
        isError: true,
      );
      return;
    }

    if (!_isEdit &&
        (selectedAssignmentId == null || selectedAssignmentId.isEmpty)) {
      showTeacherSnackBar(
        context,
        message: 'Please select a class and subject.',
        isError: true,
      );
      return;
    }

    setState(() {
      _submitting = true;
      _uploadProgress = 0;
    });

    try {
      final repo = ref.read(teacherRepositoryProvider);
      if (_isEdit) {
        await repo.updateStudyMaterial(
          widget.materialId!,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          filePath: _pickedFile?.path,
          fileName: _pickedFile?.name,
          mimeType: _pickedFile?.mimeType,
          onSendProgress: (sent, total) {
            if (mounted && total > 0) {
              setState(() => _uploadProgress = (sent / total).clamp(0.0, 1.0));
            }
          },
        );
      } else {
        await repo.uploadStudyMaterial(
          classSubjectId: selectedAssignmentId!,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          filePath: _pickedFile!.path,
          fileName: _pickedFile!.name,
          mimeType: _pickedFile!.mimeType,
          onSendProgress: (sent, total) {
            if (mounted && total > 0) {
              setState(() => _uploadProgress = (sent / total).clamp(0.0, 1.0));
            }
          },
        );
      }

      ref.invalidate(teacherStudyMaterialsProvider);
      if (!mounted) return;
      showTeacherSnackBar(
        context,
        message: _isEdit
            ? 'Study material updated'
            : 'Study material uploaded successfully',
        isSuccess: true,
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        showTeacherSnackBar(
          context,
          message: teacherFriendlyError(
            e,
            _isEdit
                ? 'Could not update study material.'
                : 'Could not upload study material.',
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final subjectsAsync = ref.watch(teacherSubjectsProvider);

    return TeacherSubpageScaffold(
      title: _isEdit ? 'Edit Material' : 'Upload Material',
      subtitle: 'PDF, DOC, DOCX, PPT, PPTX, JPG, PNG · max 30 MB',
      body: _loadingExisting
          ? const TeacherListSkeleton(itemCount: 3)
          : _existingError != null
          ? Padding(
              padding: pageInsets(context),
              child: Center(
                child: TeacherErrorState(
                  message: _existingError!,
                  onRetry: () => _fetchExisting(widget.materialId!),
                ),
              ),
            )
          : subjectsAsync.when(
              data: (data) {
                final assignments = _assignments(data);
                if (!_isEdit && assignments.isEmpty) {
                  return Padding(
                    padding: pageInsets(context),
                    child: const Center(
                      child: TeacherEmptyState(
                        icon: Icons.school_outlined,
                        title: 'No assigned classes',
                        message:
                            'You need at least one class-subject assignment before uploading study materials.',
                      ),
                    ),
                  );
                }

                String? effectiveAssignmentId;
                final classes = <String, Map<String, dynamic>>{};
                List<Map<String, dynamic>> classAssignments = const [];
                String? effectiveClassId;

                if (!_isEdit) {
                  for (final a in assignments) {
                    final cid = _classId(a);
                    if (cid.isNotEmpty) classes.putIfAbsent(cid, () => a);
                  }
                  if (_selectedClassId == null &&
                      _selectedClassSubjectId != null) {
                    final match = assignments.where(
                      (a) => _assignmentId(a) == _selectedClassSubjectId,
                    );
                    if (match.isNotEmpty) {
                      _selectedClassId = _classId(match.first);
                    }
                  }
                  effectiveClassId = classes.containsKey(_selectedClassId)
                      ? _selectedClassId!
                      : classes.keys.first;
                  classAssignments = assignments
                      .where((a) => _classId(a) == effectiveClassId)
                      .toList();
                  effectiveAssignmentId =
                      classAssignments.any(
                        (a) => _assignmentId(a) == _selectedClassSubjectId,
                      )
                      ? _selectedClassSubjectId!
                      : _assignmentId(classAssignments.first);
                }

                final existingCs = teacherMap(_existingMaterial?['classSubject']);
                final existingSub = teacherDisplayName(
                  teacherString(teacherMap(existingCs['subject'])['name']),
                );
                final existingClass = teacherDisplayName(
                  teacherString(teacherMap(existingCs['schoolClass'])['name']),
                );

                return Form(
                  key: _formKey,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      isCompactPhone(context) ? 14 : 18,
                      12,
                      isCompactPhone(context) ? 14 : 18,
                      32,
                    ),
                    children: [
                      if (_isEdit &&
                          (existingSub.isNotEmpty || existingClass.isNotEmpty))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: TeacherSurfaceCard(
                            padding: const EdgeInsets.all(14),
                            color: palette.tealTint,
                            elevated: false,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.menu_book_rounded,
                                  color: palette.primaryAction,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    [
                                      if (existingSub.isNotEmpty) existingSub,
                                      if (existingClass.isNotEmpty)
                                        existingClass,
                                    ].join(' · '),
                                    style: TeacherTypography.cardHeading
                                        .copyWith(color: palette.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (!_isEdit) ...[
                        TeacherSurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Target Class & Subject',
                                style: TeacherTypography.sectionHeading
                                    .copyWith(
                                      fontSize: 16,
                                      color: palette.textPrimary,
                                    ),
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                initialValue: effectiveClassId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Class',
                                ),
                                items: classes.entries
                                    .map(
                                      (entry) => DropdownMenuItem(
                                        value: entry.key,
                                        child: Text(
                                          _classLabel(entry.value),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _submitting
                                    ? null
                                    : (value) {
                                        if (value == null) return;
                                        final first = assignments.firstWhere(
                                          (a) => _classId(a) == value,
                                        );
                                        setState(() {
                                          _selectedClassId = value;
                                          _selectedClassSubjectId =
                                              _assignmentId(first);
                                        });
                                      },
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                initialValue: effectiveAssignmentId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Subject',
                                ),
                                items: classAssignments
                                    .map(
                                      (a) => DropdownMenuItem(
                                        value: _assignmentId(a),
                                        child: Text(
                                          _subjectLabel(a),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _submitting
                                    ? null
                                    : (value) => setState(
                                        () => _selectedClassSubjectId = value,
                                      ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TeacherSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Material Details',
                              style: TeacherTypography.sectionHeading.copyWith(
                                fontSize: 16,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _titleController,
                              enabled: !_submitting,
                              decoration: const InputDecoration(
                                labelText: 'Title',
                                hintText: 'e.g. Unit 3 Neural Networks Notes',
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Please enter a title';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _descriptionController,
                              enabled: !_submitting,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Description (optional)',
                                hintText: 'Topics covered or instructions…',
                              ),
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
                              _isEdit ? 'Replace File (optional)' : 'Select File',
                              style: TeacherTypography.sectionHeading.copyWith(
                                fontSize: 16,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Allowed: ${FilePickerService.allowedExtensions.join(', ')} · Up to 30 MB',
                              style: TeacherTypography.supporting.copyWith(
                                fontSize: 12,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_pickedFile != null)
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: palette.tealTint,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: palette.brandAccent
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: palette.primaryAction,
                                      size: 26,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _pickedFile!.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TeacherTypography.cardHeading
                                                .copyWith(
                                                  fontSize: 14,
                                                  color: palette.textPrimary,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_pickedFile!.extension} · ${_pickedFile!.readableSize}',
                                            style: TeacherTypography.supporting
                                                .copyWith(
                                                  fontSize: 12,
                                                  color: palette.primaryAction,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove file',
                                      onPressed: _submitting
                                          ? null
                                          : () => setState(
                                              () => _pickedFile = null,
                                            ),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ],
                                ),
                              )
                            else
                              InkWell(
                                onTap: _submitting ? null : _pickFile,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 28,
                                    horizontal: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.field,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: palette.primaryAction
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.cloud_upload_outlined,
                                        size: 40,
                                        color: palette.primaryAction,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _isEdit
                                            ? 'Tap to select a replacement file'
                                            : 'Tap to choose a file from device',
                                        textAlign: TextAlign.center,
                                        style: TeacherTypography.cardHeading
                                            .copyWith(
                                              color: palette.primaryAction,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (_pickedFile != null) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: _submitting ? null : _pickFile,
                                  icon: const Icon(Icons.swap_horiz_rounded),
                                  label: const Text('Choose another file'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_submitting) ...[
                        const SizedBox(height: 16),
                        TeacherSurfaceCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _isEdit
                                        ? 'Saving changes…'
                                        : 'Uploading file…',
                                    style: TeacherTypography.supporting
                                        .copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    '${(_uploadProgress * 100).round()}%',
                                    style: TeacherTypography.supporting
                                        .copyWith(
                                          color: palette.primaryAction,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: _uploadProgress > 0
                                    ? _uploadProgress
                                    : null,
                                borderRadius: BorderRadius.circular(99),
                                color: palette.primaryAction,
                                backgroundColor: palette.tealTint,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _submit(effectiveAssignmentId),
                          icon: Icon(
                            _isEdit
                                ? Icons.save_outlined
                                : Icons.cloud_upload_rounded,
                          ),
                          label: Text(
                            _submitting
                                ? (_isEdit ? 'Saving…' : 'Uploading…')
                                : (_isEdit ? 'Save Changes' : 'Upload Material'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const TeacherListSkeleton(itemCount: 3),
              error: (error, _) => Padding(
                padding: pageInsets(context),
                child: Center(
                  child: TeacherErrorState(
                    message: teacherFriendlyError(
                      error,
                      'Failed to load your assigned classes.',
                    ),
                    onRetry: () => ref.invalidate(teacherSubjectsProvider),
                  ),
                ),
              ),
            ),
    );
  }

  List<Map<String, dynamic>> _assignments(Object? value) {
    final list = value is List
        ? value
        : value is Map && value['data'] is List
        ? value['data'] as List
        : value is Map && value['subjects'] is List
        ? value['subjects'] as List
        : const [];
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => _assignmentId(item).isNotEmpty)
        .toList();
  }

  String _assignmentId(Map<String, dynamic> assignment) =>
      assignment['id']?.toString() ??
      assignment['_id']?.toString() ??
      assignment['classSubjectId']?.toString() ??
      '';

  String _classId(Map<String, dynamic> assignment) {
    final schoolClass = assignment['schoolClass'];
    return (schoolClass is Map ? schoolClass['id']?.toString() : null) ??
        assignment['classId']?.toString() ??
        '';
  }

  String _classLabel(Map<String, dynamic> assignment) {
    final schoolClass = assignment['schoolClass'];
    if (schoolClass is! Map) return 'Class';
    final name = teacherDisplayName(
      teacherString(schoolClass['name'], 'Class'),
    );
    final division = teacherString(
      schoolClass['division'] ?? schoolClass['section'],
    );
    return division.isEmpty ? name : '$name ($division)';
  }

  String _subjectLabel(Map<String, dynamic> assignment) {
    final subject = assignment['subject'];
    if (subject is! Map) return 'Subject';
    final name = teacherDisplayName(
      teacherString(subject['name'], 'Subject'),
    );
    final code = teacherString(subject['code']);
    return code.isEmpty ? name : '$name ($code)';
  }
}
