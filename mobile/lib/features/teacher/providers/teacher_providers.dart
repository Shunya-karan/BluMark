import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../data/teacher_remote_data_source.dart';
import '../data/teacher_repository.dart';

final teacherRepositoryProvider = Provider(
  (ref) => TeacherRepository(
    TeacherRemoteDataSource(ApiClient()),
    SecureStorageService(),
  ),
);

final teacherDashboardProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getDashboard();
});

final teacherDashboardSummaryProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getDashboardSummary();
});

final teacherTodayScheduleProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getTodaySchedule();
});

final teacherAttendanceSummaryProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getAttendanceSummary();
});

final teacherAssignedClassesProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getAssignedClasses();
});

final teacherClassDetailsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((
      ref,
      classId,
    ) {
      return ref.read(teacherRepositoryProvider).getClassDetails(classId);
    });

final teacherClassSubjectsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((
      ref,
      classId,
    ) {
      return ref.read(teacherRepositoryProvider).getClassSubjects(classId);
    });

final teacherClassStatisticsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((
      ref,
      classId,
    ) {
      return ref.read(teacherRepositoryProvider).getClassStatistics(classId);
    });

final teacherClassStudentsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((
      ref,
      classId,
    ) {
      return ref.read(teacherRepositoryProvider).getClassStudents(classId);
    });

final teacherClassStudentDetailsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String classId, String studentId})>((
      ref,
      arg,
    ) {
      return ref
          .read(teacherRepositoryProvider)
          .getClassStudentDetails(arg.classId, arg.studentId);
    });

final teacherTimetableProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getTimetable();
});

final teacherStudyMaterialsProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getStudyMaterials(limit: 50);
});

final teacherAttendanceHistoryProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getAttendanceHistory(limit: 50);
});

final teacherSessionRosterProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((
      ref,
      sessionId,
    ) {
      return ref
          .read(teacherRepositoryProvider)
          .getSessionAttendanceRoster(sessionId);
    });

final teacherProfileProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getProfile();
});

final teacherSubjectsProvider = FutureProvider.autoDispose((ref) {
  return ref.read(teacherRepositoryProvider).getSubjects();
});

final teacherLiveSessionProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((
      ref,
      sessionId,
    ) {
      return ref
          .read(teacherRepositoryProvider)
          .getLiveAttendanceSession(sessionId);
    });

final teacherUnreadNotificationsCountProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  try {
    final data = await ref
        .read(teacherRepositoryProvider)
        .getNotifications(1, limit: 1, unread: true);
    final pagination = data['pagination'];
    if (pagination is Map && pagination['total'] is num) {
      return (pagination['total'] as num).toInt();
    }
    final list = data['notifications'];
    if (list is List) {
      return list.where((n) => n is Map && n['readAt'] == null).length;
    }
    return 0;
  } catch (_) {
    return 0;
  }
});

/// Finds an active attendance session from recent history so the dashboard and
/// other tabs can always offer "Resume live session" even after app restart.
final teacherActiveBackendSessionProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
      try {
        final data = await ref
            .read(teacherRepositoryProvider)
            .getAttendanceHistory(page: 1, limit: 5);
        final list =
            data['sessions'] ?? data['history'] ?? data['data'] ?? const [];
        if (list is! List) return null;
        for (final item in list.whereType<Map>()) {
          if (item['status']?.toString().toUpperCase() == 'ACTIVE') {
            final expires = DateTime.tryParse(
              item['expiresAt']?.toString() ?? '',
            )?.toLocal();
            if (expires == null || expires.isAfter(DateTime.now())) {
              return Map<String, dynamic>.from(item);
            }
          }
        }
        return null;
      } catch (_) {
        return null;
      }
    });
