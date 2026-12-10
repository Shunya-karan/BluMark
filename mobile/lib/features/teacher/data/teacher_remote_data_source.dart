import 'package:dio/dio.dart';
import '../../../../core/network/api_client.dart';

class TeacherRemoteDataSource {
  const TeacherRemoteDataSource(this._client);
  final ApiClient _client;
  static const _base = '/api/v1/teacher';

  Future<Map<String, dynamic>> attendanceRisk(
    String token,
    Map<String, dynamic> filters,
  ) => _client.get(
    '$_base/attendance/risk',
    accessToken: token,
    queryParameters: filters,
  );
  Future<Map<String, dynamic>> sendAttendanceWarnings(
    String token,
    List<Map<String, dynamic>> targets,
  ) => _client.post(
    '$_base/attendance/risk/warnings',
    accessToken: token,
    data: {'targets': targets},
  );

  Future<Map<String, dynamic>> getNotifications(
    String token,
    int page, {
    int limit = 20,
    bool? unread,
  }) => _client.get(
    '$_base/notifications',
    accessToken: token,
    queryParameters: {
      'page': page,
      'limit': limit,
      if (unread != null) 'unread': unread ? 'true' : 'false',
    },
  );

  Future<Map<String, dynamic>> markNotificationRead(String token, String id) =>
      _client.patch('$_base/notifications/$id/read', accessToken: token);
  Future<Map<String, dynamic>> markAllNotificationsRead(String token) =>
      _client.patch('$_base/notifications/read-all', accessToken: token);

  Future<Map<String, dynamic>> getDashboard(String token) =>
      _client.get('$_base/dashboard', accessToken: token);

  Future<Map<String, dynamic>> getDashboardSummary(String token) =>
      _client.get('$_base/dashboard/summary', accessToken: token);

  Future<Map<String, dynamic>> getTodaySchedule(String token) =>
      _client.get('$_base/dashboard/today-schedule', accessToken: token);

  Future<Map<String, dynamic>> getAttendanceSummary(String token) =>
      _client.get('$_base/dashboard/attendance-summary', accessToken: token);

  Future<Map<String, dynamic>> getRecentActivity(String token) =>
      _client.get('$_base/dashboard/recent-activity', accessToken: token);

  Future<Map<String, dynamic>> getAssignedClasses(String token) =>
      _client.get('$_base/classes', accessToken: token);

  Future<Map<String, dynamic>> getClassDetails(String token, String classId) =>
      _client.get('$_base/classes/$classId', accessToken: token);

  Future<Map<String, dynamic>> getClassSubjects(String token, String classId) =>
      _client.get('$_base/classes/$classId/subjects', accessToken: token);

  Future<Map<String, dynamic>> getClassStatistics(
    String token,
    String classId,
  ) => _client.get('$_base/classes/$classId/statistics', accessToken: token);

  Future<Map<String, dynamic>> getClassStudents(String token, String classId) =>
      _client.get('$_base/classes/$classId/students', accessToken: token);

  Future<Map<String, dynamic>> getClassStudentsDirectory(
    String token,
    String classId, {
    int page = 1,
    int limit = 20,
    String search = '',
    String enrollmentStatus = 'active',
    String sortBy = 'fullName',
    String sortOrder = 'asc',
  }) => _client.get(
    '$_base/classes/$classId/students/directory',
    accessToken: token,
    queryParameters: {
      'page': page,
      'limit': limit,
      if (search.trim().isNotEmpty) 'search': search.trim(),
      'enrollmentStatus': enrollmentStatus,
      'sortBy': sortBy,
      'sortOrder': sortOrder,
    },
  );

  Future<Map<String, dynamic>> getClassStudentDetails(
    String token,
    String classId,
    String studentId,
  ) => _client.get(
    '$_base/classes/$classId/students/$studentId',
    accessToken: token,
  );

  Future<Map<String, dynamic>> getTimetable(String token) =>
      _client.get('$_base/timetable', accessToken: token);

  Future<Map<String, dynamic>> getTimetableByDay(String token, int weekday) =>
      _client.get('$_base/timetable/day/$weekday', accessToken: token);

  Future<Map<String, dynamic>> getStudyMaterials(
    String token, {
    int page = 1,
    int limit = 20,
    String search = '',
    String? classId,
  }) => _client.get(
    '$_base/study-materials',
    accessToken: token,
    queryParameters: {
      'page': page,
      'limit': limit,
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (classId != null && classId.isNotEmpty) 'classId': classId,
    },
  );

  Future<Map<String, dynamic>> getStudyMaterialDetails(
    String token,
    String materialId,
  ) => _client.get('$_base/study-materials/$materialId', accessToken: token);

  Future<Map<String, dynamic>> uploadStudyMaterial(
    String token, {
    required FormData formData,
    ProgressCallback? onSendProgress,
  }) => _client.postMultipart(
    '$_base/study-materials',
    formData: formData,
    accessToken: token,
    onSendProgress: onSendProgress,
  );

  Future<Map<String, dynamic>> updateStudyMaterial(
    String token,
    String materialId, {
    required FormData formData,
    ProgressCallback? onSendProgress,
  }) => _client.patchMultipart(
    '$_base/study-materials/$materialId',
    formData: formData,
    accessToken: token,
    onSendProgress: onSendProgress,
  );

  Future<Map<String, dynamic>> deleteStudyMaterial(
    String token,
    String materialId,
  ) => _client.delete('$_base/study-materials/$materialId', accessToken: token);

  Future<Map<String, dynamic>> getStudyMaterialDownloadUrl(
    String token,
    String materialId,
  ) => _client.get(
    '$_base/study-materials/$materialId/download',
    accessToken: token,
  );

  Future<Map<String, dynamic>> getAttendanceHistory(
    String token, {
    int page = 1,
    int limit = 20,
    String? classId,
  }) => _client.get(
    '$_base/attendance/history',
    accessToken: token,
    queryParameters: {
      'page': page,
      'limit': limit,
      if (classId != null && classId.isNotEmpty) 'classId': classId,
    },
  );

  Future<Map<String, dynamic>> getAttendanceSessionDetails(
    String token,
    String sessionId,
  ) => _client.get('$_base/attendance/sessions/$sessionId', accessToken: token);

  Future<Map<String, dynamic>> getSessionAttendanceRoster(
    String token,
    String sessionId,
  ) => _client.get(
    '$_base/attendance/sessions/$sessionId/attendance',
    accessToken: token,
  );

  Future<Map<String, dynamic>> createAttendanceSession(
    String token,
    Map<String, dynamic> data,
  ) => _client.post(
    '$_base/attendance/sessions',
    accessToken: token,
    data: data,
  );

  Future<Map<String, dynamic>> getLiveAttendanceSession(
    String token,
    String sessionId,
  ) => _client.get(
    '$_base/attendance/sessions/$sessionId/live',
    accessToken: token,
  );

  Future<Map<String, dynamic>> endAttendanceSession(
    String token,
    String sessionId,
  ) => _client.patch(
    '$_base/attendance/sessions/$sessionId/end',
    accessToken: token,
  );

  Future<Map<String, dynamic>> correctAttendanceRecord(
    String token,
    String sessionId,
    String recordId,
    Map<String, dynamic> data,
  ) => _client.patch(
    '$_base/attendance/sessions/$sessionId/records/$recordId',
    accessToken: token,
    data: data,
  );

  Future<Map<String, dynamic>> manuallyMarkAttendance(
    String token,
    String sessionId,
    Map<String, dynamic> data,
  ) => _client.post(
    '$_base/attendance/sessions/$sessionId/records/manual',
    accessToken: token,
    data: data,
  );

  Future<Map<String, dynamic>> bulkMarkAttendance(
    String token,
    String sessionId,
    List<Map<String, dynamic>> records,
  ) => _client.post(
    '$_base/attendance/sessions/$sessionId/records/bulk',
    accessToken: token,
    data: {'records': records},
  );

  Future<Map<String, dynamic>> issueBleCredential(
    String token,
    String sessionId,
    String publicKey,
  ) => _client.post(
    '$_base/attendance/sessions/$sessionId/ble-credential',
    accessToken: token,
    data: {'teacherKey': publicKey},
  );

  Future<Map<String, dynamic>> recordVerifiedBle(
    String token,
    String sessionId,
    Map<String, dynamic> proof,
  ) => _client.post(
    '$_base/attendance/sessions/$sessionId/records/ble-verified',
    accessToken: token,
    data: proof,
  );

  Future<Map<String, dynamic>> recordBleAttendance(
    String token,
    String sessionId,
    List<Map<String, dynamic>> records,
  ) => _client.post(
    '$_base/attendance/sessions/$sessionId/records/ble',
    accessToken: token,
    data: {'records': records},
  );

  Future<Map<String, dynamic>> bulkUpdateAttendance(
    String token,
    String sessionId,
    List<Map<String, dynamic>> records,
  ) => _client.patch(
    '$_base/attendance/sessions/$sessionId/records/bulk',
    accessToken: token,
    data: {'records': records},
  );

  Future<Map<String, dynamic>> getProfile(String token) =>
      _client.get('$_base/profile', accessToken: token);

  Future<Map<String, dynamic>> getSubjects(String token) =>
      _client.get('$_base/profile/subjects', accessToken: token);

  Future<Map<String, dynamic>> updateProfile(
    String token,
    Map<String, dynamic> data,
  ) => _client.patch('$_base/profile', accessToken: token, data: data);
}
