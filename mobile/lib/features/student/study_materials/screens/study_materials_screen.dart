import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/material_card.dart';
import '../widgets/material_search_bar.dart';

class StudyMaterialsScreen extends ConsumerStatefulWidget {
  const StudyMaterialsScreen({super.key});

  @override
  ConsumerState<StudyMaterialsScreen> createState() =>
      _StudyMaterialsScreenState();
}

class _StudyMaterialsScreenState extends ConsumerState<StudyMaterialsScreen> {
  final _searchController = TextEditingController();
  String? _openingId;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(materialsQueryProvider);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(materialsQueryProvider);
    final selectedSubjectId = ref.watch(materialsSubjectFilterProvider);
    final materials = ref.watch(materialsProvider);
    final subjectsAsync = ref.watch(subjectsProvider);
    final enrolledSubjects = subjectsAsync.maybeWhen(
      data: (data) => studentMaps(data['subjects']),
      orElse: () => const <Map<String, dynamic>>[],
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        ref.invalidate(subjectsProvider);
        try {
          await ref.read(materialsProvider.future);
        } catch (_) {
          // Provider error UI handles retry.
        }
      },
      child: StudentPage(
        title: 'Study materials',
        subtitle: 'Class notes & shared resources',
        showBack: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MaterialSearchBar(
              controller: _searchController,
              query: query,
              onChanged: (value) =>
                  ref.read(materialsQueryProvider.notifier).state = value,
              onClear: () {
                _searchController.clear();
                ref.read(materialsQueryProvider.notifier).state = '';
              },
            ),
            if (enrolledSubjects.isNotEmpty) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All subjects'),
                      selected: selectedSubjectId == null,
                      onSelected: (_) =>
                          ref
                                  .read(materialsSubjectFilterProvider.notifier)
                                  .state =
                              null,
                    ),
                    for (final item in enrolledSubjects) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(
                          studentDisplayName(
                            studentString(studentMap(item['subject'])['name']),
                          ),
                        ),
                        selected:
                            selectedSubjectId ==
                            studentString(studentMap(item['subject'])['id']),
                        onSelected: (_) =>
                            ref
                                .read(materialsSubjectFilterProvider.notifier)
                                .state = studentString(
                              studentMap(item['subject'])['id'],
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            ...materials.when(
              loading: () => const [
                StudentSkeletonBox(height: 108, radius: 18),
                SizedBox(height: 12),
                StudentSkeletonBox(height: 108, radius: 18),
                SizedBox(height: 12),
                StudentSkeletonBox(height: 108, radius: 18),
              ],
              error: (error, stack) => [
                StudentErrorRetry(
                  message: studentFriendlyError(
                    error,
                    'Unable to load study materials right now.',
                  ),
                  onRetry: () async => ref.invalidate(materialsProvider),
                ),
              ],
              data: (data) {
                final items = studentMaps(data['materials']);
                final hasFilter =
                    query.trim().isNotEmpty || selectedSubjectId != null;
                if (items.isEmpty) {
                  return [
                    StudentEmptyCard(
                      icon: Icons.folder_open_outlined,
                      title: hasFilter
                          ? 'No matching materials'
                          : 'No study materials available',
                      message: hasFilter
                          ? 'Try a different search term or subject filter.'
                          : 'Materials shared with your class will appear here.',
                      actionLabel: hasFilter ? 'Reset filters' : null,
                      onAction: hasFilter
                          ? () {
                              _searchController.clear();
                              ref.read(materialsQueryProvider.notifier).state =
                                  '';
                              ref
                                  .read(materialsSubjectFilterProvider.notifier)
                                  .state = null;
                            }
                          : null,
                    ),
                  ];
                }
                return items
                    .map(
                      (item) => MaterialCard(
                        material: item,
                        opening: _openingId == studentString(item['id']),
                        onOpen: _openingId == null
                            ? () => _openMaterial(item)
                            : null,
                      ),
                    )
                    .toList();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMaterial(Map<String, dynamic> material) async {
    if (_openingId != null) return;
    final id = studentString(material['id']);
    setState(() => _openingId = id);
    try {
      final data = await ref
          .read(studentRepositoryProvider)
          .materialDownload(id);
      if (!mounted) return;
      final url = Uri.tryParse(studentString(data['downloadUrl']));
      if (url == null ||
          !await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw StateError('The material link could not be opened.');
      }
    } catch (_) {
      if (mounted) {
        showStudentSnackBar(
          context,
          message: 'Unable to open this material. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }
}
