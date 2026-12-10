import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';
import '../../providers/student_providers.dart';

class AttendanceInsightsScreen extends ConsumerStatefulWidget {
  const AttendanceInsightsScreen({super.key});
  @override
  ConsumerState<AttendanceInsightsScreen> createState() =>
      _AttendanceInsightsScreenState();
}

class _AttendanceInsightsScreenState
    extends ConsumerState<AttendanceInsightsScreen> {
  String search = '';
  String sort = 'Risk';
  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return StudentAsyncPage(
      value: ref.watch(attendanceInsightsProvider),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 4)),
      onRefresh: () async => ref.invalidate(attendanceInsightsProvider),
      builder: (data) {
        final policy = studentMap(data['policy']);
        final overall = studentMap(data['overall']);
        final all = studentMaps(data['subjects']);
        final subjects = all
            .where(
              (item) => studentString(
                item['subjectName'],
              ).toLowerCase().contains(search.toLowerCase()),
            )
            .toList();
        const rank = {
          'CRITICAL': 0,
          'AT_RISK': 1,
          'WARNING': 2,
          'ON_TRACK': 3,
          'INSUFFICIENT_DATA': 4,
        };
        subjects.sort((a, b) {
          if (sort == 'Name') {
            return studentString(
              a['subjectName'],
            ).compareTo(studentString(b['subjectName']));
          }
          if (sort == 'Risk') {
            return (rank[a['risk']] ?? 5).compareTo(rank[b['risk']] ?? 5);
          }
          final ap = (a['attendancePercentage'] as num?)?.toDouble();
          final bp = (b['attendancePercentage'] as num?)?.toDouble();
          if (ap == null) return bp == null ? 0 : 1;
          if (bp == null) return -1;
          return sort == 'Lowest' ? ap.compareTo(bp) : bp.compareTo(ap);
        });
        return StudentPage(
          title: 'Attendance insights',
          subtitle: 'Plan your attendance using recorded sessions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudentSurfaceCard(
                color: palette.lightBlue,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Overall attendance',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      overall['attendancePercentage'] == null
                          ? 'No sessions yet'
                          : '${overall['attendancePercentage']}%',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      'Planning target: ${policy['targetPercent']}% · ${overall['attendedSessions']} of ${overall['totalSessions']} sessions attended',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      policy['targetSource'] == 'DEFAULT'
                          ? 'This is the default planning target. Confirm your institution requirement separately.'
                          : 'Individual subjects can have their own target.',
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        for (final risk in rank.keys)
                          Chip(
                            backgroundColor: _riskSurface(risk, palette),
                            side: BorderSide(
                              color: _riskColor(
                                risk,
                                palette,
                              ).withValues(alpha: 0.35),
                            ),
                            label: Text(
                              '${_riskLabel(risk)}: ${all.where((item) => item["risk"] == risk).length}',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Search subjects',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => search = value),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: sort,
                decoration: const InputDecoration(labelText: 'Sort by'),
                items: const ['Risk', 'Lowest', 'Highest', 'Name']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (value) => setState(() => sort = value ?? 'Risk'),
              ),
              const SizedBox(height: 16),
              if (subjects.isEmpty) const Text('No subjects to show.'),
              for (final item in subjects)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StudentSurfaceCard(
                    color: _riskSurface(item['risk'], palette),
                    borderColor: _riskColor(
                      item['risk'],
                      palette,
                    ).withValues(alpha: 0.35),
                    elevated: false,
                    child: InkWell(
                      onTap: () => _showDetails(context, item),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  studentDisplayName(
                                    studentString(
                                      item['subjectName'],
                                      'Subject',
                                    ),
                                  ),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ),
                              Text(
                                item['attendancePercentage'] == null
                                    ? '—'
                                    : '${item['attendancePercentage']}%',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _riskLabel(studentString(item['risk'])),
                            style: TextStyle(
                              color: _riskColor(item['risk'], palette),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (item['attendancePercentage']
                              case final num percentage)
                            LinearProgressIndicator(
                              value: percentage.toDouble() / 100,
                              color: _riskColor(item['risk'], palette),
                              backgroundColor: _riskColor(
                                item['risk'],
                                palette,
                              ).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            '${item['presentSessions']} of ${item['totalSessions']} attended · Tap for planning details',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showDetails(BuildContext context, Map<String, dynamic> subject) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SubjectInsightScreen(
          subjectId: studentString(subject['subjectId']),
        ),
      ),
    );
  }
}

class _SubjectInsightScreen extends ConsumerStatefulWidget {
  const _SubjectInsightScreen({required this.subjectId});
  final String subjectId;

  @override
  ConsumerState<_SubjectInsightScreen> createState() =>
      _SubjectInsightScreenState();
}

class _SubjectInsightScreenState extends ConsumerState<_SubjectInsightScreen> {
  int page = 1;
  String? kind;

  @override
  Widget build(BuildContext context) {
    final source = attendanceInsightDetailProvider((
      subjectId: widget.subjectId,
      page: page,
      kind: kind,
    ));
    final palette = StudentPalette.of(context);
    return StudentAsyncPage(
      value: ref.watch(source),
      skeleton: const Scaffold(body: StudentListSkeleton(itemCount: 4)),
      onRefresh: () async {
        ref.invalidate(source);
        await ref.read(source.future);
      },
      builder: (data) {
        final subject = studentMap(data['subject']);
        final trend = studentMaps(data['trend']);
        final history = studentMaps(data['history']);
        final upcoming = studentMaps(data['upcoming']);
        final pagination = studentMap(data['pagination']);
        final kinds = (data['kinds'] as List? ?? []).whereType<String>();
        return StudentPage(
          title: studentDisplayName(
            studentString(subject['name'], 'Subject attendance'),
          ),
          subtitle: [
            subject['code'],
            data['teacher'],
          ].whereType<String>().join(' · '),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (kinds.any((value) => value != 'UNCLASSIFIED'))
                DropdownButtonFormField<String>(
                  initialValue: kind ?? 'ALL',
                  decoration: const InputDecoration(labelText: 'Session type'),
                  items: ['ALL', ...kinds]
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(_kindLabel(value)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() {
                    kind = value == 'ALL' ? null : value;
                    page = 1;
                  }),
                ),
              const SizedBox(height: 12),
              StudentSurfaceCard(
                color: _riskSurface(data['risk'], palette),
                borderColor: _riskColor(
                  data['risk'],
                  palette,
                ).withValues(alpha: 0.35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _riskLabel(studentString(data['risk'])),
                      style: TextStyle(
                        color: _riskColor(data['risk'], palette),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      data['attendancePercentage'] == null
                          ? 'No counted sessions'
                          : "${data['attendancePercentage']}%",
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      "Target ${data['targetPercent']}% · ${data['attendedSessions']} attended · ${data['missedSessions']} missed",
                    ),
                    if (data['attendancePercentage'] != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        data['requiredSessions'] == null
                            ? 'Future sessions alone cannot recover this target.'
                            : "Consecutive sessions needed: ${data['requiredSessions']}",
                      ),
                      Text("Safe absences: ${data['safeAbsences']}"),
                      Text(
                        "Attend next: ${data['afterAttending']}% · Miss next: ${data['afterMissing']}%",
                      ),
                    ],
                  ],
                ),
              ),
              if (trend.length >= 2) ...[
                const SizedBox(height: 16),
                const StudentSectionTitle(title: 'Monthly attendance trend'),
                StudentSurfaceCard(
                  child: Column(
                    children: [
                      for (final point in trend)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                "${point['month']} · ${point['percentage']}% (${point['attended']}/${point['total']})",
                              ),
                              LinearProgressIndicator(
                                value:
                                    (point['percentage'] as num).toDouble() /
                                    100,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const StudentSectionTitle(title: 'Upcoming timetable'),
              if (upcoming.isEmpty) const Text('No matching timetable slots.'),
              for (final slot in upcoming)
                ListTile(
                  title: Text(_date(slot['nextOccurrence'])),
                  subtitle: Text(
                    [
                      _kindLabel(studentString(slot['kind'])),
                      slot['room'],
                    ].whereType<String>().join(' · '),
                  ),
                ),
              const Text(
                'Weekly timetable slots may change. The number of sessions left in the term is unconfirmed.',
              ),
              const SizedBox(height: 16),
              const StudentSectionTitle(title: 'Attendance history'),
              if (history.isEmpty)
                const Text('No attendance sessions to show.'),
              for (final record in history)
                ListTile(
                  title: Text(_date(record['startTime'])),
                  subtitle: Text(_kindLabel(studentString(record['kind']))),
                  trailing: Text(
                    studentDisplayName(studentString(record['status'])),
                  ),
                ),
              if (page > 1 || page < studentInt(pagination['totalPages']))
                Wrap(
                  spacing: 12,
                  children: [
                    TextButton(
                      onPressed: page > 1 ? () => setState(() => page--) : null,
                      child: const Text('Previous'),
                    ),
                    TextButton(
                      onPressed: page < studentInt(pagination['totalPages'])
                          ? () => setState(() => page++)
                          : null,
                      child: const Text('Next'),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(studentString(value))?.toLocal();
    if (date == null) return 'Date unavailable';
    final time = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(date));
    return '${studentDate(date)} · $time';
  }

  String _kindLabel(String value) => switch (value) {
    'LECTURE' => 'Lecture',
    'PRACTICAL' => 'Practical',
    'UNCLASSIFIED' => 'Unclassified',
    _ => 'All types',
  };
}

String _riskLabel(String risk) => switch (risk) {
  'CRITICAL' => 'Critical',
  'AT_RISK' => 'At risk',
  'WARNING' => 'Warning',
  'ON_TRACK' => 'On track',
  _ => 'Insufficient data',
};
Color _riskColor(dynamic risk, StudentPalette palette) => switch (risk) {
  'CRITICAL' || 'AT_RISK' => palette.error,
  'WARNING' => palette.dark ? palette.warning : const Color(0xff92400e),
  'ON_TRACK' => palette.teal,
  _ => palette.textSecondary,
};

Color _riskSurface(Object? risk, StudentPalette palette) => switch (risk) {
  'CRITICAL' || 'AT_RISK' => palette.rose,
  'WARNING' => palette.amber,
  'ON_TRACK' => palette.green,
  _ => palette.field,
};
