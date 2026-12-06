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
  String? _openingId;

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(materialsQueryProvider);
    final materials = ref.watch(materialsProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(materialsProvider);
        try {
          await ref.read(materialsProvider.future);
        } catch (_) {
          // The provider's error state displays the retry action.
        }
      },
      child: StudentPage(
        title: 'Study materials',
        showBack: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MaterialSearchBar(
              onChanged: (value) =>
                  ref.read(materialsQueryProvider.notifier).state = value,
            ),
            const SizedBox(height: 20),
            ...materials.when(
              loading: () => [
                const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Loading study materials',
                  ),
                ),
              ],
              error: (error, stack) => [
                StudentErrorRetry(
                  onRetry: () async => ref.invalidate(materialsProvider),
                ),
              ],
              data: (data) {
                final items = studentMaps(data['materials']);
                if (items.isEmpty) {
                  return [
                    StudentEmptyCard(
                      icon: Icons.folder_open_outlined,
                      title: query.isEmpty
                          ? 'No study materials available'
                          : 'No matching materials',
                      message: query.isEmpty
                          ? 'Materials shared with your class will appear here.'
                          : 'Try a different search term.',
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open this material. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }
}
