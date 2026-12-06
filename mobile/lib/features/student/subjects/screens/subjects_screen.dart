import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';
import '../widgets/subject_card.dart';

class SubjectsScreen extends ConsumerWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(attendanceSummaryProvider);
    final summaryBySubjectId = <String, Map<String, dynamic>>{};
    summaryAsync.whenData((summary) {
      for (final item in studentMaps(summary['subjects'])) {
        final id = studentString(item['subjectId']);
        if (id.isNotEmpty) summaryBySubjectId[id] = item;
      }
    });

    return StudentAsyncPage(
      value: ref.watch(subjectsProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 4)),
      onRefresh: () async {
        ref.invalidate(subjectsProvider);
        ref.invalidate(attendanceSummaryProvider);
      },
      builder: (data) {
        final subjects = studentMaps(data['subjects']);
        return StudentPage(
          title: 'My subjects',
          subtitle: subjects.isNotEmpty
              ? '${subjects.length} enrolled ${subjects.length == 1 ? 'subject' : 'subjects'}'
              : 'Enrolled courses',
          showBack: true,
          child: subjects.isEmpty
              ? const StudentEmptyCard(
                  icon: Icons.menu_book_outlined,
                  title: 'No subjects assigned',
                  message: 'Your enrolled subjects will appear here.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final subject in subjects)
                      SubjectCard(
                        subject: subject,
                        attendanceSummary: summaryBySubjectId[studentString(
                          studentMap(subject['subject'])['id'],
                        )],
                        onOpenMaterials: () {
                          final subjectId = studentString(
                            studentMap(subject['subject'])['id'],
                          );
                          ref
                              .read(materialsSubjectFilterProvider.notifier)
                              .state = subjectId.isEmpty ? null : subjectId;
                          context.push('/student/materials');
                        },
                      ),
                  ],
                ),
        );
      },
    );
  }
}
