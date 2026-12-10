import 'package:dio/dio.dart';
import '../../../../core/storage/secure_storage_service.dart';
import 'teacher_remote_data_source.dart';

class TeacherRepository {
  TeacherRepository(this._remote, this._storage);
  final TeacherRemoteDataSource _remote;
  final SecureStorageService _storage;

  Future<String> _getToken() async {
    final token = await _storage.getAccessToken();
    if (token == null) throw StateError('Session has expired');
    return token;
  }

  Future<Map<String, dynamic>> attendanceRisk(
    Map<String, dynamic> filters,
  ) async => _remote.attendanceRisk(await _getToken(), filters);
  Future<Map<String, dynamic>> sendAttendanceWarnings(
    List<Map<String, dynamic>> targets,
  ) async => _remote.sendAttendanceWarnings(await _getToken(), targets);

  Future<Map<String, dynamic>> getNotifications(
    int page, {
    int limit = 20,
    bool? unread,
  }) async {
    final token = await _getToken();
    return _remote.getNotifications(token, page, limit: limit, unread: unread);
  }

  Future<void> markNotificationRead(String id) async {
    await _remote.markNotificationRead(await _getToken(), id);
  }

  Future<void> markAllNotificationsRead() async {
    await _remote.markAllNotificationsRead(await _getToken());
  }

  Future<Map<String, dynamic>> getDashboard() async {
    final token = await _getToken();
    return _remote.getDashboard(token);
  }

  Future<Map<String, dynamic>> getDashboardSummary() async {
    final token = await _getToken();
    return _remote.getDashboardSummary(token);
  }

  Future<Map<String, dynamic>> getTodaySchedule() async {
    final token = await _getToken();
    return _remote.getTodaySchedule(token);
  }

  Future<Map<String, dynamic>> getAttendanceSummary() async {
    final token = await _getToken();
    return _remote.getAttendanceSummary(token);
  }

  Future<Map<String, dynamic>> getAssignedClasses() async {
    final token = await _getToken();
    return _remote.getAssignedClasses(token);
  }

  Future<Map<String, dynamic>> getClassDetails(String classId) async {
    final token = await _getToken();
    return _remote.getClassDetails(token, classId);
  }

  Future<Map<String, dynamic>> getClassSubjects(String classId) async {
    final token = await _getToken();
    return _remote.getClassSubjects(token, classId);
  }

  Future<Map<String, dynamic>> getClassStatistics(String classId) async {
    final token = await _getToken();
    return _remote.getClassStatistics(token, classId);
  }

  Future<Map<String, dynamic>> getClassStudents(String classId) async {
    final token = await _getToken();
    return _remote.getClassStudents(token, classId);
  }

  Future<Map<String, dynamic>> getClassStudentsDirectory(
    String classId, {
    int page = 1,
    int limit = 20,
    String search = '',
    String enrollmentStatus = 'active',
    String sortBy = 'fullName',
    String sortOrder = 'asc',
  }) async {
    final token = await _getToken();
    return _remote.getClassStudentsDirectory(
      token,
      classId,
      page: page,
      limit: limit,
      search: search,
      enrollmentStatus: enrollmentStatus,
      sortBy: sortBy,
      sortOrder: sortOrder,
    );
  }

  Future<Map<String, dynamic>> getClassStudentDetails(
    String classId,
    String studentId,
  ) async {
    final token = await _getToken();
    return _remote.getClassStudentDetails(token, classId, studentId);
  }

  Future<Map<String, dynamic>> getTimetable() async {
    final token = await _getToken();
    return _remote.getTimetable(token);
  }

  Future<Map<String, dynamic>> getTimetableByDay(int weekday) async {
    final token = await _getToken();
    return _remote.getTimetableByDay(token, weekday);
  }

  Future<Map<String, dynamic>> getStudyMaterials({
    int page = 1,
    int limit = 20,
    String search = '',
    String? classId,
  }) async {
    final token = await _getToken();
    return _remote.getStudyMaterials(
      token,
      page: page,
      limit: limit,
      search: search,
      classId: classId,
    );
  }

  Future<Map<String, dynamic>> getStudyMaterialDetails(
    String materialId,
  ) async {
    final token = await _getToken();
    return _remote.getStudyMaterialDetails(token, materialId);
  }

  Future<Map<String, dynamic>> uploadStudyMaterial({
    required String classSubjectId,
    required String title,
    String? description,
    required String filePath,
    required String fileName,
    String? mimeType,
    ProgressCallback? onSendProgress,
  }) async {
    final token = await _getToken();
    final multipartFile = await MultipartFile.fromFile(
      filePath,
      filename: fileName,
      contentType: mimeType != null && mimeType.contains('/')
          ? DioMediaType.parse(mimeType)
          : null,
    );
    final formData = FormData.fromMap({
      'classSubjectId': classSubjectId,
      'title': title.trim(),
      if (description != null && description.trim().isNotEmpty)
        'description': description.trim(),
      'file': multipartFile,
    });
    return _remote.uploadStudyMaterial(
      token,
      formData: formData,
      onSendProgress: onSendProgress,
    );
  }

  Future<Map<String, dynamic>> updateStudyMaterial(
    String materialId, {
    String? title,
    String? description,
    String? filePath,
    String? fileName,
    String? mimeType,
    ProgressCallback? onSendProgress,
  }) async {
    final token = await _getToken();
    final map = <String, dynamic>{};
    if (title != null) map['title'] = title.trim();
    if (description != null) {
      map['description'] = description.trim().isEmpty
          ? null
          : description.trim();
    }
    if (filePath != null && fileName != null) {
      map['file'] = await MultipartFile.fromFile(
        filePath,
        filename: fileName,
        contentType: mimeType != null && mimeType.contains('/')
            ? DioMediaType.parse(mimeType)
            : null,
      );
    }
    final formData = FormData.fromMap(map);
    return _remote.updateStudyMaterial(
      token,
      materialId,
      formData: formData,
      onSendProgress: onSendProgress,
    );
  }

  Future<Map<String, dynamic>> deleteStudyMaterial(String materialId) async {
    final token = await _getToken();
    return _remote.deleteStudyMaterial(token, materialId);
  }

  Future<Map<String, dynamic>> getStudyMaterialDownloadUrl(
    String materialId,
  ) async {
    final token = await _getToken();
    return _remote.getStudyMaterialDownloadUrl(token, materialId);
  }

  Future<Map<String, dynamic>> getAttendanceHistory({
    int page = 1,
    int limit = 20,
    String? classId,
  }) async {
    final token = await _getToken();
    return _remote.getAttendanceHistory(
      token,
      page: page,
      limit: limit,
      classId: classId,
    );
  }

  Future<Map<String, dynamic>> getAttendanceSessionDetails(
    String sessionId,
  ) async {
    final token = await _getToken();
    return _remote.getAttendanceSessionDetails(token, sessionId);
  }

  Future<Map<String, dynamic>> getSessionAttendanceRoster(
    String sessionId,
  ) async {
    final token = await _getToken();
    final data = await _remote.getSessionAttendanceRoster(token, sessionId);
    final students = data['students'];
    if (students is! List) return data;
    return {
      ...data,
      'roster': students.whereType<Map>().map((student) {
        final attendance = student['attendance'];
        final details = student['studentDetails'];
        return {
          'student': {
            ...student,
            'studentNumber': details is Map ? details['studentNumber'] : null,
          },
          'attendance': attendance is Map
              ? {...attendance, 'id': attendance['recordId']}
              : <String, dynamic>{},
        };
      }).toList(),
    };
  }

  Future<Map<String, dynamic>> createAttendanceSession(
    Map<String, dynamic> data,
  ) async {
    final token = await _getToken();
    return _remote.createAttendanceSession(token, data);
  }

  Future<Map<String, dynamic>> getLiveAttendanceSession(
    String sessionId,
  ) async {
    final token = await _getToken();
    return _remote.getLiveAttendanceSession(token, sessionId);
  }

  Future<Map<String, dynamic>> endAttendanceSession(String sessionId) async {
    final token = await _getToken();
    return _remote.endAttendanceSession(token, sessionId);
  }

  Future<Map<String, dynamic>> correctAttendanceRecord({
    required String sessionId,
    required String recordId,
    required String status,
    String? notes,
  }) async {
    final token = await _getToken();
    return _remote.correctAttendanceRecord(token, sessionId, recordId, {
      'status': status,
      'notes': ?notes,
    });
  }

  Future<Map<String, dynamic>> manuallyMarkAttendance({
    required String sessionId,
    required String studentId,
    required String status,
    String? notes,
  }) async {
    final token = await _getToken();
    return _remote.manuallyMarkAttendance(token, sessionId, {
      'studentId': studentId,
      'status': status,
      'notes': ?notes,
    });
  }

  Future<Map<String, dynamic>> bulkMarkAttendance({
    required String sessionId,
    required List<Map<String, dynamic>> records,
  }) async {
    final token = await _getToken();
    return _remote.bulkMarkAttendance(token, sessionId, records);
  }

  Future<Map<String, dynamic>> issueBleCredential(
    String sessionId,
    String publicKey,
  ) async =>
      _remote.issueBleCredential(await _getToken(), sessionId, publicKey);

  Future<Map<String, dynamic>> recordVerifiedBle(
    String sessionId,
    Map<String, dynamic> proof, {
    int? expectedGeneration,
  }) async {
    final generation =
        expectedGeneration ?? SecureStorageService.sessionGeneration;
    final token = await _getToken();
    if (generation != SecureStorageService.sessionGeneration) {
      throw StateError('Teacher account changed');
    }
    return _remote.recordVerifiedBle(token, sessionId, proof);
  }

  Future<Map<String, dynamic>> recordBleAttendance({
    required String sessionId,
    required List<Map<String, dynamic>> records,
  }) async {
    final token = await _getToken();
    return _remote.recordBleAttendance(token, sessionId, records);
  }

  Future<Map<String, dynamic>> bulkUpdateAttendance({
    required String sessionId,
    required List<Map<String, dynamic>> records,
  }) async {
    final token = await _getToken();
    return _remote.bulkUpdateAttendance(token, sessionId, records);
  }

  Future<Map<String, dynamic>> getProfile() async {
    final token = await _getToken();
    return _remote.getProfile(token);
  }

  Future<Map<String, dynamic>> getSubjects() async {
    final token = await _getToken();
    return _remote.getSubjects(token);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    final token = await _getToken();
    return _remote.updateProfile(token, {'fullName': fullName, 'phone': phone});
  }
}
