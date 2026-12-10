import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/secure_storage_service.dart';

final correctionRepositoryProvider = Provider((ref) => CorrectionRepository());

final teacherPendingCorrectionsProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final data = await ref.watch(correctionRepositoryProvider).list(true, {
    'limit': '1',
    'status': 'PENDING',
  });
  return (data['counts'] as Map?)?['PENDING'] as int? ?? 0;
});

class CorrectionRepository {
  final _client = ApiClient();
  final _storage = SecureStorageService();

  String _path(bool teacher) =>
      '/api/v1/${teacher ? 'teacher' : 'student'}/attendance/correction-requests';

  Future<String> _token() async =>
      await _storage.getAccessToken() ??
      (throw StateError('Sign in to view your attendance requests.'));

  Future<Map<String, dynamic>> list(
    bool teacher,
    Map<String, dynamic> filters,
  ) async => _client.get(
    _path(teacher),
    accessToken: await _token(),
    queryParameters: filters,
  );

  Future<Map<String, dynamic>> detail(bool teacher, String id) async =>
      _client.get('${_path(teacher)}/$id', accessToken: await _token());

  Future<Map<String, dynamic>> submit(
    String sessionId,
    String status,
    String reason,
  ) async => _client.post(
    _path(false),
    accessToken: await _token(),
    data: {'sessionId': sessionId, 'requestedStatus': status, 'reason': reason},
  );

  Future<Map<String, dynamic>> decide(
    bool teacher,
    String id, {
    String? decision,
    String? remarks,
  }) async => _client.patch(
    '${_path(teacher)}/$id/${teacher ? 'review' : 'cancel'}',
    accessToken: await _token(),
    data: teacher ? {'decision': decision, 'reviewerRemarks': remarks} : null,
  );
}
