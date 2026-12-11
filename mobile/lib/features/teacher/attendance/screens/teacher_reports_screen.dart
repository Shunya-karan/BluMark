import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../presentation/widgets/teacher_ui.dart';

const _types = {
  'daily': 'Daily attendance',
  'session': 'Individual session',
  'weekly': 'Weekly attendance',
  'monthly': 'Monthly attendance',
  'custom': 'Custom date range',
  'subject': 'Subject-wise attendance',
  'student': 'Student-wise attendance',
  'defaulter': 'Defaulter report',
  'lecture': 'Lecture attendance',
  'practical': 'Practical attendance',
  'correction': 'Attendance corrections',
};

class TeacherReportsScreen extends StatefulWidget {
  const TeacherReportsScreen({super.key});
  @override
  State<TeacherReportsScreen> createState() => _ReportsState();
}

class _ReportsState extends State<TeacherReportsScreen> {
  static const _apiPath = '/api/v1/teacher/attendance/reports';
  static const _files = MethodChannel('blumark/attendance_reports');
  final _api = ApiClient();
  final _storage = SecureStorageService();
  String _type = 'monthly', _format = 'xlsx';
  String? _classId, _assignment, _period, _session, _kind, _status, _student;
  DateTimeRange? _range;
  Map<String, dynamic>? _preview;
  String? _file;
  int? _fileGeneration;
  String? _operation;
  double? _progress;
  String? _error;
  late Future<Map<String, dynamic>> _options;
  Future<Map<String, dynamic>>? _sessions;

  Future<String> _token() async =>
      await _storage.getAccessToken() ?? (throw StateError('Sign in again.'));

  Future<Map<String, dynamic>> _loadOptions([String? assignment]) async =>
      _api.get(
        '$_apiPath/options',
        accessToken: await _token(),
        queryParameters: {'assignmentId': ?assignment},
      );

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().toUtc();
    _range = DateTimeRange(
      start: DateTime(now.year, now.month),
      end: DateTime(now.year, now.month, now.day),
    );
    _options = _loadOptions();
  }

  String _day(DateTime value) => value.toIso8601String().split('T').first;

  void _change(VoidCallback action) {
    setState(() {
      action();
      _preview = null;
      _file = null;
      _fileGeneration = null;
      _error = null;
    });
  }

  Map<String, dynamic>? _query() {
    final range = _range;
    if (_assignment == null ||
        range == null ||
        (_type == 'session' && _session == null) ||
        (_type == 'student' && _student == null)) {
      return null;
    }
    return {
      'assignmentId': _assignment,
      'type': _type,
      'format': _format,
      'from': _day(range.start),
      'to': _day(range.end),
      if (_type == 'session') 'sessionId': _session,
      if (_type == 'student') 'studentId': _student,
      if (_kind != null && !const {'lecture', 'practical'}.contains(_type))
        'kind': _kind,
      if (_status != null && _type != 'correction') 'status': _status,
    };
  }

  Future<void> _dates() async {
    final today = DateTime.now().toUtc();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: _range,
    );
    if (mounted && range != null) _change(() => _range = range);
  }

  Future<void> _run(bool download) async {
    final query = _query();
    if (query == null || _operation != null) return;
    final range = _range!;
    final limit = const {'daily': 1, 'weekly': 7, 'monthly': 31}[_type] ?? 93;
    final start = DateTime.utc(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final end = DateTime.utc(range.end.year, range.end.month, range.end.day);
    if (end.difference(start).inDays >= limit) {
      setState(() => _error = 'Choose a date range of $limit days or fewer.');
      return;
    }
    final generation = SecureStorageService.sessionGeneration;
    setState(() {
      _operation = download ? 'Generating report…' : 'Loading preview…';
      _progress = null;
      _error = null;
    });
    try {
      final token = await _token();
      if (!mounted || generation != SecureStorageService.sessionGeneration) {
        return;
      }
      if (download) {
        final bytes = await _api.downloadReport(
          '$_apiPath/download',
          token,
          query,
          onProgress: (received, total) {
            if (mounted && total > 0) {
              setState(
                () => _progress = (received / total).clamp(0, 1).toDouble(),
              );
            }
          },
        );
        if (!mounted || generation != SecureStorageService.sessionGeneration) {
          return;
        }
        final file = await _files.invokeMethod<String>('save', {
          'bytes': bytes,
          'format': query['format'],
        });
        if (mounted && generation == SecureStorageService.sessionGeneration) {
          setState(() {
            _file = file;
            _fileGeneration = generation;
          });
        }
      } else {
        final data = await _api.get(
          '$_apiPath/preview',
          accessToken: token,
          queryParameters: query,
        );
        if (mounted && generation == SecureStorageService.sessionGeneration) {
          setState(() => _preview = data);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Unable to prepare this report. Check the selections and try a shorter date range.',
        );
      }
    } finally {
      if (mounted) setState(() => _operation = null);
    }
  }

  Future<void> _fileAction(String action) async {
    if (_file == null ||
        _fileGeneration != SecureStorageService.sessionGeneration) {
      return;
    }
    try {
      await _files.invokeMethod<void>(action, {'id': _file});
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Unable to access the file. Generate a fresh report and check that a compatible app is installed.',
        );
      }
    }
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> values,
    ValueChanged<String?> changed, {
    bool all = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        if (all) const DropdownMenuItem(value: null, child: Text('All')),
        for (final entry in values.entries)
          DropdownMenuItem(
            value: entry.key,
            child: Text(
              entry.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _operation == null ? changed : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance reports')),
      body: FutureBuilder(
        future: _options,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _options = _loadOptions()),
                child: const Text('Could not load assignments. Retry'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final assignments = teacherMaps(snapshot.data!['assignments']);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Generate attendance report',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              const Text(
                'Choose a teaching assignment and the attendance records to include. Dates use UTC.',
              ),
              const SizedBox(height: 16),
              if (assignments.isEmpty)
                const Text('No teaching assignments are available.'),
              TeacherSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _select(
                      'Academic period',
                      _period,
                      {
                        for (final a in assignments)
                          if (a['period'] case final String period)
                            period: period,
                      },
                      (value) => _change(() {
                        _period = value;
                        _classId = null;
                        _assignment = null;
                        _session = null;
                      }),
                      all: true,
                    ),
                    _select(
                      'Class',
                      _classId,
                      {
                        for (final a in assignments)
                          if (_period == null || a['period'] == _period)
                            a['classId'] as String: a['className'] as String,
                      },
                      (value) => _change(() {
                        _classId = value;
                        _assignment = null;
                        _session = null;
                      }),
                    ),
                    _select(
                      'Subject',
                      _assignment,
                      {
                        for (final a in assignments)
                          if (a['classId'] == _classId)
                            a['id'] as String: a['subjectName'] as String,
                      },
                      (value) => _change(() {
                        _assignment = value;
                        _session = null;
                        _student = null;
                        if (value != null) {
                          _sessions = _loadOptions(value);
                        }
                      }),
                    ),
                    _select(
                      'Report type',
                      _type,
                      _types,
                      (value) => _change(() {
                        _type = value ?? 'monthly';
                        _session = null;
                        final today = DateTime.now().toUtc();
                        final end = DateTime(
                          today.year,
                          today.month,
                          today.day,
                        );
                        final start = switch (_type) {
                          'daily' => end,
                          'weekly' => end.subtract(const Duration(days: 6)),
                          _ => DateTime(end.year, end.month),
                        };
                        _range = DateTimeRange(start: start, end: end);
                        if (_type == 'session' && _assignment != null) {
                          _sessions = _loadOptions(_assignment);
                        }
                      }),
                    ),
                    if (_type == 'session' && _assignment != null)
                      FutureBuilder(
                        future: _sessions,
                        builder: (context, data) {
                          if (data.hasError) {
                            return TextButton(
                              onPressed: () => setState(
                                () => _sessions = _loadOptions(_assignment),
                              ),
                              child: const Text(
                                'Could not load sessions. Retry',
                              ),
                            );
                          }
                          if (!data.hasData) {
                            return const LinearProgressIndicator();
                          }
                          final sessions = teacherMaps(data.data!['sessions']);
                          if (sessions.isEmpty) {
                            return const Text(
                              'No completed sessions in this assignment.',
                            );
                          }
                          return _select(
                            'Session',
                            _session,
                            {
                              for (final row in sessions)
                                row['id'] as String: teacherString(
                                  row['startsAt'],
                                ).replaceFirst('T', ' '),
                            },
                            (value) => _change(() {
                              _session = value;
                              final match = sessions.firstWhere(
                                (row) => row['id'] == value,
                              );
                              final date = DateTime.parse(
                                match['startsAt'] as String,
                              ).toUtc();
                              final day = DateTime(
                                date.year,
                                date.month,
                                date.day,
                              );
                              _range = DateTimeRange(start: day, end: day);
                            }),
                          );
                        },
                      ),
                    if (_type == 'student' && _assignment != null)
                      FutureBuilder(
                        future: _sessions,
                        builder: (context, data) {
                          if (data.hasError) {
                            return TextButton(
                              onPressed: () => setState(
                                () => _sessions = _loadOptions(_assignment),
                              ),
                              child: const Text(
                                'Could not load students. Retry',
                              ),
                            );
                          }
                          if (!data.hasData) {
                            return const LinearProgressIndicator();
                          }
                          return _select(
                            'Student',
                            _student,
                            {
                              for (final student in teacherMaps(
                                data.data?['students'],
                              ))
                                student['id'] as String: [
                                  student['name'],
                                  student['rollNumber'],
                                ].whereType<String>().join(' · '),
                            },
                            (value) => _change(() => _student = value),
                            all: true,
                          );
                        },
                      ),
                    if (_type != 'session')
                      OutlinedButton.icon(
                        onPressed: _operation == null ? _dates : null,
                        icon: const Icon(Icons.date_range_outlined),
                        label: Text(
                          _range == null
                              ? 'Choose date range'
                              : '${_day(_range!.start)} – ${_day(_range!.end)}',
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (!const {'lecture', 'practical'}.contains(_type))
                      _select(
                        'Session type',
                        _kind,
                        const {
                          'LECTURE': 'Lecture',
                          'PRACTICAL': 'Practical',
                          'UNCLASSIFIED': 'Unclassified',
                        },
                        (value) => _change(() => _kind = value),
                        all: true,
                      ),
                    if (_type != 'correction')
                      _select(
                        'Recorded attendance status',
                        _status,
                        const {
                          'PRESENT': 'Present',
                          'ABSENT': 'Absent',
                          'LATE': 'Late',
                          'EXCUSED': 'Excused',
                          'UNMARKED': 'Unmarked',
                        },
                        (value) => _change(() => _status = value),
                        all: true,
                      ),
                    const Text('Export format'),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'xlsx',
                          icon: Icon(Icons.table_chart_outlined),
                          label: Text('Excel'),
                        ),
                        ButtonSegment(
                          value: 'pdf',
                          icon: Icon(Icons.picture_as_pdf_outlined),
                          label: Text('PDF'),
                        ),
                      ],
                      selected: {_format},
                      onSelectionChanged: _operation == null
                          ? (value) => _change(() => _format = value.first)
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Exports contain student information. Share them only with authorized recipients.',
              ),
              if (_preview case final Map<String, dynamic> preview) ...[
                const SizedBox(height: 12),
                TeacherSurfaceCard(
                  child: Text(
                    "${preview['students']} students · ${preview['recordCount']} detail rows\n${preview['policy']}",
                  ),
                ),
              ],
              if (_error case final String error)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(error, style: TextStyle(color: colors.error)),
                ),
              if (_operation case final String operation) ...[
                const SizedBox(height: 12),
                Text(operation),
                LinearProgressIndicator(value: _progress),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _query() == null || _operation != null
                        ? null
                        : () => _run(false),
                    child: const Text('Preview report'),
                  ),
                  FilledButton.icon(
                    onPressed: _query() == null || _operation != null
                        ? null
                        : () => _run(true),
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Generate and download'),
                  ),
                ],
              ),
              if (_file != null) ...[
                const SizedBox(height: 14),
                const Text('Report ready'),
                Wrap(
                  spacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _fileAction('open'),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open file'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _fileAction('share'),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share'),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
