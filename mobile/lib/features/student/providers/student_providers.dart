import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/student_repository.dart';

final studentRepositoryProvider = Provider<StudentRepository>(
  (ref) => createStudentRepository(),
);
final studentDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>(
      (ref) => ref.watch(studentRepositoryProvider).dashboard(),
    );
final attendanceInsightsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
      var active = true;
      ref.onDispose(() => active = false);
      final data = await ref
          .watch(studentRepositoryProvider)
          .attendanceInsights();
      if (active && studentAlertsCreated(data)) {
        ref.invalidate(unreadNotificationsProvider);
        ref.invalidate(notificationsProvider);
      }
      return data;
    });

bool studentAlertsCreated(Map<String, dynamic> data) =>
    (data['alertsCreated'] as num? ?? 0) > 0;

final attendanceInsightDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String subjectId, int page, String? kind})>(
      (ref, key) => ref
          .watch(studentRepositoryProvider)
          .attendanceInsightDetail(
            key.subjectId,
            page: key.page,
            kind: key.kind,
          ),
    );

final attendanceSummaryProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>(
      (ref) => ref.watch(studentRepositoryProvider).attendanceSummary(),
    );
final attendanceHistoryProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>(
      (ref) => ref.watch(studentRepositoryProvider).attendanceHistory(),
    );
final attendanceStatusFilterProvider = StateProvider<String?>((ref) => null);
final attendanceSubjectFilterProvider = StateProvider<String?>((ref) => null);
final attendanceFromFilterProvider = StateProvider<DateTime?>((ref) => null);
final attendanceToFilterProvider = StateProvider<DateTime?>((ref) => null);
final filteredAttendanceHistoryProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>(
      (ref) => ref
          .watch(studentRepositoryProvider)
          .attendanceHistory(
            status: ref.watch(attendanceStatusFilterProvider),
            subjectId: ref.watch(attendanceSubjectFilterProvider),
            from: ref.watch(attendanceFromFilterProvider),
            to: ref.watch(attendanceToFilterProvider),
          ),
    );
final timetableProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(studentRepositoryProvider).timetable(),
);
final subjectsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(studentRepositoryProvider).subjects(),
);
final materialsQueryProvider = StateProvider<String>((ref) => '');
final materialsSubjectFilterProvider = StateProvider<String?>((ref) => null);
final materialsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref
      .watch(studentRepositoryProvider)
      .materials(
        search: ref.watch(materialsQueryProvider),
        subjectId: ref.watch(materialsSubjectFilterProvider),
      ),
);
final notificationsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(studentRepositoryProvider).notifications(),
);
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final inbox = await ref
      .watch(studentRepositoryProvider)
      .notifications(unreadOnly: true);
  final pagination = inbox['pagination'];
  return pagination is Map && pagination['total'] is int
      ? pagination['total'] as int
      : 0;
});
final profileProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(studentRepositoryProvider).profile(),
);
final deviceProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(studentRepositoryProvider).device(),
);
