import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../presentation/widgets/teacher_ui.dart';
import '../../providers/teacher_providers.dart';

final teacherRiskSummaryProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(teacherRepositoryProvider).attendanceRisk({}),
);

const _labels = {
  'CRITICAL': 'Critical',
  'AT_RISK': 'Below required attendance',
  'WARNING': 'At risk of falling below the target',
  'ON_TRACK': 'On track',
  'INSUFFICIENT_DATA': 'Insufficient data',
};

String _status(Map<String, dynamic> row) => _labels[row['risk']] ?? 'Unknown';
bool _canWarn(Map<String, dynamic> row) =>
    const {'CRITICAL', 'AT_RISK', 'WARNING'}.contains(row['risk']);
String _rate(dynamic value) =>
    value is num ? '${value.toStringAsFixed(2)}%' : 'No data';

Color _riskTint(TeacherPalette palette, Object? risk) => switch (risk) {
  'CRITICAL' || 'AT_RISK' => palette.redTint,
  'WARNING' => palette.amberTint,
  'ON_TRACK' => palette.greenTint,
  _ => palette.neutralTint,
};

class _RiskOverview extends StatelessWidget {
  const _RiskOverview(this.summary);
  final Map<String, dynamic> summary;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final most = teacherMap(summary['mostAffected']);
    return TeacherSurfaceCard(
      color: palette.redTint,
      borderColor: palette.error.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.monitor_heart_outlined, color: palette.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Risk overview',
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: palette.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final metric in const {
                'students': 'Students in scope',
                'defaulters': 'Below target',
                'critical': 'Critical',
                'attention': 'Need attention',
              }.entries)
                Container(
                  constraints: const BoxConstraints(minWidth: 112),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        teacherString(summary[metric.key]?.toString(), '—'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        metric.value,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (most.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              "Most affected: ${most['label']} · ${most['count']} in this assignment",
            ),
          ],
        ],
      ),
    );
  }
}

class TeacherRiskDashboardCard extends ConsumerWidget {
  const TeacherRiskDashboardCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = TeacherPalette.of(context);
    final summary = teacherMap(
      ref.watch(teacherRiskSummaryProvider).valueOrNull?['summary'],
    );
    final most = teacherMap(summary['mostAffected']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TeacherSurfaceCard(
        color: palette.blueTint,
        borderColor: palette.error.withValues(alpha: 0.35),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.monitor_heart_outlined, color: palette.error),
          title: Text(
            'Attendance risk',
            style: TextStyle(color: palette.error, fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            summary.isEmpty
                ? 'View defaulters'
                : "${summary['students']} students · ${summary['defaulters']} below target · ${summary['critical']} critical · ${summary['attention']} need attention"
                      "${most.isEmpty ? '' : '\nMost affected: ${most['label']} (${most['count']})'}",
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/teacher/attendance/risk'),
        ),
      ),
    );
  }
}

class TeacherRiskScreen extends ConsumerStatefulWidget {
  const TeacherRiskScreen({super.key});
  @override
  ConsumerState<TeacherRiskScreen> createState() => _RiskState();
}

class _RiskState extends ConsumerState<TeacherRiskScreen> {
  final filters = <String, dynamic>{};
  final selected = <String, Map<String, dynamic>>{};
  int page = 1;
  bool sending = false;
  Map<String, dynamic> previous = {};
  late Future<Map<String, dynamic>> result;

  @override
  void initState() {
    super.initState();
    result = load();
  }

  Future<Map<String, dynamic>> load() => ref
      .read(teacherRepositoryProvider)
      .attendanceRisk({...filters, 'page': page});

  void update(String key, String? value) {
    setState(() {
      if (value == null || value.isEmpty) {
        filters.remove(key);
      } else {
        filters[key] = value;
      }
      if (key == 'classId') filters.remove('subjectId');
      page = 1;
      selected.clear();
      result = load();
    });
  }

  Widget filter(String key, String title, Map<String, String> options) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String>(
          key: ValueKey((key, filters[key])),
          initialValue: filters[key] as String?,
          isExpanded: true,
          decoration: InputDecoration(labelText: title),
          items: [
            const DropdownMenuItem(value: '', child: Text('All')),
            ...options.entries.map(
              (item) => DropdownMenuItem(
                value: item.key,
                child: Text(item.value, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (value) => update(key, value),
        ),
      );

  Future<void> dates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (!mounted || range == null) return;
    setState(() {
      filters['from'] = range.start.toIso8601String().split('T').first;
      filters['to'] = range.end.toIso8601String().split('T').first;
      selected.clear();
      page = 1;
      result = load();
    });
  }

  Future<void> send() async {
    final items = selected.values.toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send attendance warnings?'),
        content: SingleChildScrollView(
          child: Text(
            "${items.map((row) => row['name']).toSet().join(', ')}\n\nPlease review your attendance and speak with your teacher about next steps.",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => sending = true);
    try {
      final response = await ref
          .read(teacherRepositoryProvider)
          .sendAttendanceWarnings(
            items
                .map(
                  (r) => <String, dynamic>{
                    'assignmentId': r['assignmentId'],
                    'studentId': r['studentId'],
                  },
                )
                .toList(),
          );
      if (!mounted) return;
      setState(selected.clear);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "${response['sent']} warnings sent. Recent duplicates were skipped.",
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to send warnings. Refresh the list and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'Attendance risk',
        style: TextStyle(color: TeacherPalette.of(context).error),
      ),
    ),
    body: FutureBuilder(
      future: result,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData) {
          previous = snapshot.data!;
        }
        final assignments = teacherMaps(previous['assignments']);
        final rows = teacherMaps(previous['rows']);
        final palette = TeacherPalette.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (previous['summary']
                case final Map<String, dynamic> summary) ...[
              _RiskOverview(summary),
              const SizedBox(height: 16),
            ],
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search name or roll number',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (value) => update('search', value),
            ),
            const SizedBox(height: 10),
            TeacherSurfaceCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                leading: const Icon(Icons.tune_rounded),
                title: const Text('Filters and sorting'),
                subtitle: filters.isEmpty
                    ? null
                    : Text(
                        '${filters.length - (filters.containsKey('to') ? 1 : 0)} active',
                      ),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                children: [
                  filter('classId', 'Class', {
                    for (final a in assignments)
                      a['classId'] as String: [
                        teacherMap(a['schoolClass'])['name'],
                        teacherMap(a['schoolClass'])['division'],
                      ].whereType<String>().join(' '),
                  }),
                  filter('subjectId', 'Subject', {
                    for (final a in assignments)
                      if (filters['classId'] == null ||
                          a['classId'] == filters['classId'])
                        a['subjectId'] as String: a['subjectName'] as String,
                  }),
                  filter('period', 'Academic year', {
                    for (final a in assignments)
                      if (teacherMap(a['schoolClass'])['academicYear']
                          case final String year)
                        year: year,
                  }),
                  filter('kind', 'Session type', const {
                    'LECTURE': 'Lecture',
                    'PRACTICAL': 'Practical',
                    'UNCLASSIFIED': 'Unclassified',
                  }),
                  filter('risk', 'Risk', _labels),
                  filter('sort', 'Attendance order', const {
                    'lowest': 'Lowest first',
                    'highest': 'Highest first',
                  }),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: dates,
                  child: Text(
                    filters.containsKey('from')
                        ? "${filters['from']} to ${filters['to']}"
                        : 'Date range',
                  ),
                ),
                if (filters.containsKey('from'))
                  TextButton(
                    onPressed: () {
                      filters.remove('to');
                      update('from', null);
                    },
                    child: const Text('Clear dates'),
                  ),
                if (selected.isNotEmpty)
                  FilledButton(
                    onPressed: sending ? null : send,
                    child: Text('Warn ${selected.length} selected'),
                  ),
              ],
            ),
            if (snapshot.connectionState != ConnectionState.done)
              const LinearProgressIndicator()
            else if (snapshot.hasError)
              TextButton(
                onPressed: () => setState(() => result = load()),
                child: const Text('Could not load attendance risk. Retry'),
              )
            else ...[
              if (rows.isEmpty) const Text('No students match these filters.'),
              if (rows.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 10),
                  child: Text(
                    'Student results',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TeacherSurfaceCard(
                    padding: const EdgeInsets.all(12),
                    color: _riskTint(palette, row['risk']),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        "${row['name']} · ${row['rollNumber'] ?? 'No roll number'}",
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("${row['className']} · ${row['subjectName']}"),
                          const SizedBox(height: 7),
                          Text(
                            _status(row),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "${_rate(row['attendancePercentage'])} · ${row['targetPercent']}% target",
                          ),
                          if (row['attendancePercentage']
                              case final num rate) ...[
                            const SizedBox(height: 5),
                            LinearProgressIndicator(
                              value: rate.toDouble() / 100,
                              minHeight: 5,
                              borderRadius: BorderRadius.circular(8),
                              color: switch (row['risk']) {
                                'CRITICAL' || 'AT_RISK' => palette.error,
                                'WARNING' => palette.warning,
                                _ => palette.success,
                              },
                            ),
                          ],
                          const SizedBox(height: 7),
                          Text(
                            "${row['attended']} attended · ${row['missed']} missed · ${row['total']} counted",
                          ),
                        ],
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => _StudentRisk(
                            studentId: row['studentId'] as String,
                            filters: Map.of(filters),
                          ),
                        ),
                      ),
                      trailing: _canWarn(row)
                          ? Checkbox(
                              semanticLabel:
                                  "Select ${row['name']} for a warning",
                              value: selected.containsKey(row['studentId']),
                              onChanged: sending
                                  ? null
                                  : (on) => setState(() {
                                      if (on == true && selected.length < 20) {
                                        selected[row['studentId'] as String] =
                                            row;
                                      } else {
                                        selected.remove(row['studentId']);
                                      }
                                    }),
                            )
                          : null,
                    ),
                  ),
                ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: page <= 1
                        ? null
                        : () => setState(() {
                            page--;
                            result = load();
                          }),
                    child: const Text('Previous'),
                  ),
                  TextButton(
                    onPressed: page >= (previous['totalPages'] as int? ?? 0)
                        ? null
                        : () => setState(() {
                            page++;
                            result = load();
                          }),
                    child: const Text('Next'),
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

class _StudentRisk extends ConsumerStatefulWidget {
  const _StudentRisk({required this.studentId, required this.filters});
  final String studentId;
  final Map<String, dynamic> filters;
  @override
  ConsumerState<_StudentRisk> createState() => _StudentRiskState();
}

class _StudentRiskState extends ConsumerState<_StudentRisk> {
  late final Future<Map<String, dynamic>> detail;
  @override
  void initState() {
    super.initState();
    final filters = {...widget.filters}
      ..remove('search')
      ..remove('risk');
    detail = ref.read(teacherRepositoryProvider).attendanceRisk({
      ...filters,
      'studentId': widget.studentId,
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Student attendance insights')),
    body: FutureBuilder(
      future: detail,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Student attendance is unavailable.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = teacherMaps(snapshot.data!['rows']);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (rows.isNotEmpty)
              Text("${rows.first['name']} · ${rows.first['rollNumber'] ?? ''}"),
            for (final row in rows)
              Card(
                color: _riskTint(TeacherPalette.of(context), row['risk']),
                child: ExpansionTile(
                  title: Text(
                    "${row['subjectName']} · ${_rate(row['attendancePercentage'])}",
                  ),
                  subtitle: Text("${row['className']} · ${_status(row)}"),
                  childrenPadding: const EdgeInsets.all(16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      "Target: ${row['targetPercent']}% · ${row['attended']} of ${row['total']} attended",
                    ),
                    if (row['requiredSessions'] case final int needed
                        when needed > 0)
                      Text(
                        'Recommend attending the next $needed counted sessions.',
                      ),
                    if (row['requiredSessions'] == null && row['total'] != 0)
                      const Text(
                        'Discuss the attendance target with the institution. Future sessions alone cannot reach this target.',
                      ),
                    Text(
                      "Pending corrections: ${teacherMaps(row['pendingCorrections']).length} · Recent missed sessions: ${teacherMaps(row['recentMissed']).length}",
                    ),
                    for (final month in teacherMaps(row['trend']))
                      Text("${month['month']} · ${_rate(month['percentage'])}"),
                    for (final entry in teacherMaps(row['history']))
                      Text(
                        "${teacherDate(entry['startsAt'])} · ${teacherDisplayName(teacherString(entry['status']))} · ${teacherDisplayName(teacherString(entry['kind']))}",
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}
