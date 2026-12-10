import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_exception.dart';
import '../student/presentation/widgets/student_ui.dart';
import '../student/providers/student_providers.dart';
import '../teacher/providers/teacher_providers.dart';
import 'correction_repository.dart';

String correctionPath(bool teacher) =>
    '/${teacher ? 'teacher' : 'student'}/attendance/correction-requests';

String correctionStatus(Object? value) => switch (value) {
  'PENDING' => 'Pending',
  'APPROVED' => 'Approved',
  'REJECTED' => 'Rejected',
  'CANCELLED' => 'Cancelled',
  'PRESENT' => 'Present',
  'LATE' => 'Late',
  'ABSENT' => 'Absent',
  'EXCUSED' => 'Excused',
  _ => 'No attendance record',
};

String _subject(Map<String, dynamic> item) => studentString(
  studentMap(
    studentMap(studentMap(item['session'])['classSubject'])['subject'],
  )['name'],
  'Class session',
);

String _date(dynamic value) => '${studentDate(value)} · ${studentTime(value)}';

void _message(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        error is ApiException &&
                error.statusCode != null &&
                error.statusCode! < 500
            ? error.message
            : 'Could not complete the request. Please try again.',
      ),
    ),
  );
}

void _refreshAttendance(WidgetRef ref) {
  ref.invalidate(studentDashboardProvider);
  ref.invalidate(attendanceSummaryProvider);
  ref.invalidate(attendanceHistoryProvider);
  ref.invalidate(filteredAttendanceHistoryProvider);
  ref.invalidate(attendanceInsightsProvider);
  ref.invalidate(attendanceInsightDetailProvider);
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadNotificationsProvider);
}

Color _requestAccent(BuildContext context, Object? status) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  return switch (status) {
    'SUBMITTED' => dark ? const Color(0xff7dd3fc) : const Color(0xff075985),
    'PENDING' => dark ? const Color(0xfffcd34d) : const Color(0xff92400e),
    'APPROVED' => dark ? const Color(0xff86efac) : const Color(0xff166534),
    'REJECTED' => dark ? const Color(0xfffca5a5) : const Color(0xff991b1b),
    _ => theme.colorScheme.onSurfaceVariant,
  };
}

Color _requestSurface(BuildContext context, Object? status) {
  final theme = Theme.of(context);
  return Color.alphaBlend(
    _requestAccent(
      context,
      status,
    ).withValues(alpha: theme.brightness == Brightness.dark ? 0.16 : 0.09),
    theme.colorScheme.surface,
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final Object? status;

  @override
  Widget build(BuildContext context) {
    final color = _requestAccent(context, status);
    return Chip(
      backgroundColor: color.withValues(alpha: 0.10),
      side: BorderSide(color: color.withValues(alpha: 0.35)),
      label: Text(correctionStatus(status), style: TextStyle(color: color)),
    );
  }
}

class CorrectionRequestsScreen extends ConsumerStatefulWidget {
  const CorrectionRequestsScreen({super.key, required this.teacher});
  final bool teacher;
  @override
  ConsumerState<CorrectionRequestsScreen> createState() =>
      _CorrectionRequestsState();
}

class _CorrectionRequestsState extends ConsumerState<CorrectionRequestsScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _status = 'ALL';
  DateTimeRange? _dates;
  int _page = 1;
  late Future<Map<String, dynamic>> _requests;

  Future<Map<String, dynamic>> _load() {
    final dates = _dates;
    return ref.read(correctionRepositoryProvider).list(widget.teacher, {
      'page': '$_page',
      if (_status != 'ALL') 'status': _status,
      if (_query.isNotEmpty) 'search': _query,
      if (dates != null) ...{
        'from': dates.start.toUtc().toIso8601String(),
        'to': DateTime(
          dates.end.year,
          dates.end.month,
          dates.end.day + 1,
        ).subtract(const Duration(milliseconds: 1)).toUtc().toIso8601String(),
      },
    });
  }

  @override
  void initState() {
    super.initState();
    _requests = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload({bool reset = false}) async {
    setState(() {
      if (reset) _page = 1;
      _requests = _load();
    });
    try {
      await _requests;
    } catch (_) {
      /* Rendered by FutureBuilder. */
    }
  }

  @override
  Widget build(BuildContext context) {
    final teacher = widget.teacher;
    return Scaffold(
      appBar: AppBar(
        title: Text(teacher ? 'Attendance requests' : 'My attendance requests'),
        actions: [
          if (!teacher)
            IconButton(
              tooltip: 'New request',
              icon: const Icon(Icons.add),
              onPressed: () =>
                  context.push('/student/attendance/correction-candidates'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                labelText: 'Search requests',
                prefixIcon: Icon(Icons.search),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (value) {
                _query = value.trim();
                _reload(reset: true);
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                DropdownButton<String>(
                  value: _status,
                  items: ['ALL', 'PENDING', 'APPROVED', 'REJECTED', 'CANCELLED']
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(
                            value == 'ALL'
                                ? 'All statuses'
                                : correctionStatus(value),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    _status = value ?? 'ALL';
                    _reload(reset: true);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    _dates == null
                        ? 'Date range'
                        : '${studentDate(_dates!.start)} – ${studentDate(_dates!.end)}',
                  ),
                  onPressed: () async {
                    final now = DateTime.now();
                    final dates = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: now,
                      initialDateRange: _dates,
                    );
                    if (mounted && dates != null) {
                      _dates = dates;
                      _reload(reset: true);
                    }
                  },
                ),
                if (_dates != null)
                  TextButton(
                    onPressed: () {
                      _dates = null;
                      _reload(reset: true);
                    },
                    child: const Text('Clear dates'),
                  ),
              ],
            ),
            FutureBuilder(
              future: _requests,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const _Loading();
                }
                if (snapshot.hasError) return _Retry(onRetry: _reload);
                final result = studentMap(snapshot.data);
                final counts = studentMap(result['counts']);
                final items = studentMaps(result['requests']);
                final total = counts.values.fold<int>(
                  0,
                  (sum, value) => sum + studentInt(value),
                );
                final pages = studentInt(
                  studentMap(result['pagination'])['totalPages'],
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 6,
                      children: [
                        Chip(label: Text('$total total')),
                        for (final status in [
                          'PENDING',
                          'APPROVED',
                          'REJECTED',
                          'CANCELLED',
                        ])
                          Chip(
                            label: Text(
                              '${studentInt(counts[status])} ${correctionStatus(status).toLowerCase()}',
                            ),
                          ),
                      ],
                    ),
                    if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No requests match your filters.'),
                      ),
                    for (final item in items)
                      Card(
                        color: _requestSurface(context, item['status']),
                        child: ListTile(
                          title: Text(_subject(item)),
                          subtitle: Text(
                            [
                              if (teacher)
                                studentString(
                                  studentMap(item['student'])['fullName'],
                                ),
                              _date(studentMap(item['session'])['startsAt']),
                            ].join('\n'),
                          ),
                          trailing: _StatusChip(item['status']),
                          onTap: () async {
                            await context.push(
                              '${correctionPath(teacher)}/${item['id']}',
                            );
                            if (mounted) _reload();
                          },
                        ),
                      ),
                    if (_page > 1 || _page < pages)
                      Wrap(
                        spacing: 12,
                        children: [
                          TextButton(
                            onPressed: _page > 1
                                ? () {
                                    _page--;
                                    _reload();
                                  }
                                : null,
                            child: const Text('Previous'),
                          ),
                          TextButton(
                            onPressed: _page < pages
                                ? () {
                                    _page++;
                                    _reload();
                                  }
                                : null,
                            child: const Text('Next'),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class CorrectionCandidatesScreen extends ConsumerStatefulWidget {
  const CorrectionCandidatesScreen({super.key});
  @override
  ConsumerState<CorrectionCandidatesScreen> createState() => _CandidatesState();
}

class _CandidatesState extends ConsumerState<CorrectionCandidatesScreen> {
  int _page = 1;
  late Future<Map<String, dynamic>> _history;
  @override
  void initState() {
    super.initState();
    _history = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      ref.read(studentRepositoryProvider).attendanceHistory(page: _page);

  void _reload() => setState(() => _history = _load());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose a session')),
    body: FutureBuilder(
      future: _history,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        if (snapshot.hasError) return _Retry(onRetry: _reload);
        final data = studentMap(snapshot.data);
        final records = studentMaps(data['records']).where(
          (record) =>
              (record['correctionOptions'] as List?)?.isNotEmpty ?? false,
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (records.isEmpty)
              const Text('No correction-eligible sessions on this page.'),
            for (final record in records)
              Card(
                child: ListTile(
                  title: Text(
                    studentString(studentMap(record['subject'])['name']),
                  ),
                  subtitle: Text(_date(record['startTime'])),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await context.push(
                      '/student/attendance/correction-new',
                      extra: record,
                    );
                    if (mounted) _reload();
                  },
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: _page > 1
                      ? () {
                          _page--;
                          _reload();
                        }
                      : null,
                  child: const Text('Previous'),
                ),
                TextButton(
                  onPressed:
                      _page <
                          studentInt(
                            studentMap(data['pagination'])['totalPages'],
                          )
                      ? () {
                          _page++;
                          _reload();
                        }
                      : null,
                  child: const Text('Next'),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

class NewCorrectionScreen extends ConsumerStatefulWidget {
  const NewCorrectionScreen({super.key, required this.record});
  final Map<String, dynamic> record;
  @override
  ConsumerState<NewCorrectionScreen> createState() => _NewCorrectionState();
}

class _NewCorrectionState extends ConsumerState<NewCorrectionScreen> {
  final _reason = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _status;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final status = _status;
    if (_busy || !_form.currentState!.validate() || status == null) return;
    final reason = _reason.text.trim();
    setState(() => _busy = true);
    try {
      final confirmed = await _confirm(
        context,
        'Submit correction request?',
        'Requested status: ${correctionStatus(status)}\n\n$reason\n\nYour teacher will review this request.',
      );
      if (!mounted || !confirmed) return;
      final request = await ref
          .read(correctionRepositoryProvider)
          .submit(studentString(widget.record['sessionId']), status, reason);
      if (!mounted) return;
      _refreshAttendance(ref);
      context.pushReplacement('${correctionPath(false)}/${request['id']}');
    } catch (error) {
      if (mounted) _message(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final options = (record['correctionOptions'] as List? ?? [])
        .whereType<String>();
    return Scaffold(
      appBar: AppBar(title: const Text('Request a correction')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              studentString(studentMap(record['subject'])['name']),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(_date(record['startTime'])),
            Text(studentString(studentMap(record['teacher'])['fullName'])),
            Text(studentString(record['sessionKind'], 'Unclassified session')),
            Text(
              'Current status: ${correctionStatus(record['id'] == null ? null : record['status'])}',
            ),
            const SizedBox(height: 16),
            const Text(
              'Explain what happened and what should be corrected. Each session accepts one request.',
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(
                labelText: 'Requested attendance status',
              ),
              items: options
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(correctionStatus(value)),
                    ),
                  )
                  .toList(),
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _status = value),
              validator: (value) =>
                  value == null ? 'Choose an attendance status.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reason,
              enabled: !_busy,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'Reason'),
              validator: (value) => (value?.trim().length ?? 0) < 15
                  ? 'Enter at least 15 characters.'
                  : null,
            ),
            FilledButton(
              onPressed: _busy || options.isEmpty ? null : _submit,
              child: Text(_busy ? 'Please wait…' : 'Review request'),
            ),
          ],
        ),
      ),
    );
  }
}

class CorrectionDetailScreen extends ConsumerStatefulWidget {
  const CorrectionDetailScreen({
    super.key,
    required this.teacher,
    required this.id,
  });
  final bool teacher;
  final String id;

  @override
  ConsumerState<CorrectionDetailScreen> createState() =>
      _CorrectionDetailState();
}

class _CorrectionDetailState extends ConsumerState<CorrectionDetailScreen> {
  late Future<Map<String, dynamic>> _request;
  final _remarks = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _request = _load();
  }

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() async {
    final request = await ref
        .read(correctionRepositoryProvider)
        .detail(widget.teacher, widget.id);
    if (mounted && !widget.teacher && request['status'] == 'APPROVED') {
      _refreshAttendance(ref);
    }
    return request;
  }

  Future<void> _decide(String decision) async {
    if (_busy || (widget.teacher && !_form.currentState!.validate())) return;
    final label = switch (decision) {
      'APPROVED' => 'Approve',
      'REJECTED' => 'Reject',
      _ => 'Cancel',
    };
    final confirmed = await _confirm(
      context,
      '$label this request?',
      decision == 'APPROVED'
          ? 'This changes the attendance record and notifies the student.'
          : 'This finalizes the request and preserves the attendance record.',
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(correctionRepositoryProvider)
          .decide(
            widget.teacher,
            widget.id,
            decision: decision,
            remarks: _remarks.text.trim(),
          );
      if (!mounted) return;
      if (widget.teacher) {
        ref.invalidate(teacherPendingCorrectionsProvider);
        ref.invalidate(teacherAttendanceSummaryProvider);
        ref.invalidate(teacherAttendanceHistoryProvider);
        ref.invalidate(teacherDashboardProvider);
        ref.invalidate(teacherDashboardSummaryProvider);
      } else {
        _refreshAttendance(ref);
      }
      setState(() => _request = Future.value(result));
    } catch (error) {
      if (mounted) _message(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Attendance request')),
    body: FutureBuilder(
      future: _request,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Loading();
        }
        if (snapshot.hasError) {
          return _Retry(onRetry: () => setState(() => _request = _load()));
        }
        final request = studentMap(snapshot.data);
        final session = studentMap(request['session']);
        final kind = studentMap(session['timetableSlot'])['attendanceKind'];
        final pending = request['status'] == 'PENDING';
        final stale = request['originalChanged'] == true;
        final student = studentMap(request['student']);
        return Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _subject(request),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(_date(session['startsAt'])),
              Text(studentString(studentMap(session['teacher'])['fullName'])),
              if (kind != null) Text(studentDisplayName(studentString(kind))),
              if (widget.teacher)
                Text(
                  [
                    studentString(student['fullName']),
                    studentString(
                      studentMap(student['studentDetails'])['studentNumber'],
                    ),
                  ].where((part) => part.isNotEmpty).join(' · '),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: _StatusChip(request['status']),
              ),
              SelectableText('Request reference: ${request['id']}'),
              const SizedBox(height: 8),
              Card(
                color: _requestSurface(context, request['status']),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Original status: ${correctionStatus(request['originalStatus'])}',
                      ),
                      Text(
                        'Requested status: ${correctionStatus(request['requestedStatus'])}',
                      ),
                      const SizedBox(height: 12),
                      const Text('Reason'),
                      SelectableText(studentString(request['reason'])),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Timeline', style: Theme.of(context).textTheme.titleMedium),
              Card(
                color: _requestSurface(context, 'SUBMITTED'),
                elevation: 0,
                child: ListTile(
                  leading: Icon(
                    Icons.send_outlined,
                    color: _requestAccent(context, 'SUBMITTED'),
                  ),
                  title: const Text('Submitted'),
                  subtitle: Text(_date(request['createdAt'])),
                ),
              ),
              if (request['reviewedAt'] != null)
                Card(
                  color: _requestSurface(context, request['status']),
                  elevation: 0,
                  child: ListTile(
                    leading: Icon(
                      Icons.fact_check_outlined,
                      color: _requestAccent(context, request['status']),
                    ),
                    title: Text(correctionStatus(request['status'])),
                    subtitle: Text(
                      [
                        _date(request['reviewedAt']),
                        studentString(
                          studentMap(request['reviewer'])['fullName'],
                        ),
                        studentString(request['reviewerRemarks']),
                      ].where((part) => part.isNotEmpty).join('\n'),
                    ),
                  ),
                ),
              if (request['cancelledAt'] != null)
                Card(
                  color: _requestSurface(context, 'CANCELLED'),
                  elevation: 0,
                  child: ListTile(
                    leading: Icon(
                      Icons.cancel_outlined,
                      color: _requestAccent(context, 'CANCELLED'),
                    ),
                    title: const Text('Cancelled'),
                    subtitle: Text(_date(request['cancelledAt'])),
                  ),
                ),
              if (stale)
                Text(
                  'Attendance changed after submission. Current status: ${correctionStatus(request['currentStatus'])}. Review the class record before rejecting this request.',
                ),
              if (pending && widget.teacher) ...[
                TextFormField(
                  controller: _remarks,
                  enabled: !_busy,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Decision reason',
                  ),
                  validator: (value) => (value?.trim().length ?? 0) < 5
                      ? 'Enter at least 5 characters.'
                      : null,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy || stale
                          ? null
                          : () => _decide('APPROVED'),
                      child: const Text('Approve'),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _decide('REJECTED'),
                      child: const Text('Reject'),
                    ),
                  ],
                ),
              ] else if (pending)
                OutlinedButton(
                  onPressed: _busy ? null : () => _decide('CANCELLED'),
                  child: const Text('Cancel request'),
                ),
            ],
          ),
        );
      },
    ),
  );
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Unable to load attendance requests.'),
        TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}
