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
                    const Text(
                      'Planning target is configured by the service; confirm your institution requirement separately.',
                    ),
                    Text(
                      '${all.where((s) => s['risk'] == 'CRITICAL' || s['risk'] == 'AT_RISK').length} below target · ${all.where((s) => s['risk'] == 'WARNING').length} need attention',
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
                    child: InkWell(
                      onTap: () => _showDetails(context, item, policy),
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
                          LinearProgressIndicator(
                            value: item['attendancePercentage'] == null
                                ? 0
                                : (item['attendancePercentage'] as num)
                                          .toDouble() /
                                      100,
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

  void _showDetails(
    BuildContext context,
    Map<String, dynamic> subject,
    Map<String, dynamic> policy,
  ) {
    final count = subject['totalSessions'] as int;
    final required = subject['requiredSessions'];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                studentDisplayName(studentString(subject['subjectName'])),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(studentString(subject['subjectCode'])),
              if (subject['teacher'] != null)
                Text('Teacher: ${subject['teacher']}'),
              const SizedBox(height: 16),
              Text('Planning target: ${policy['targetPercent']}%'),
              Text(
                'Attended: ${subject['presentSessions']} · Missed: ${subject['absentSessions']}',
              ),
              if (count == 0)
                const Text(
                  'Planning becomes available after your first recorded session.',
                )
              else ...[
                Text(
                  required == null
                      ? 'The target cannot be reached with future sessions alone.'
                      : 'Consecutive sessions needed: $required',
                ),
                Text(
                  'Safe absences at the current target: ${subject['safeAbsences']}',
                ),
                Text(
                  'After attending the next session: ${subject['afterAttending']}%',
                ),
                Text(
                  'After missing the next session: ${subject['afterMissing']}%',
                ),
                const SizedBox(height: 8),
                const Text(
                  'Projections assume each future session counts equally.',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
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
  'WARNING' => palette.warning,
  'ON_TRACK' => palette.teal,
  _ => palette.textSecondary,
};
