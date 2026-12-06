import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class AttendanceSummaryCard extends StatelessWidget {
  const AttendanceSummaryCard({
    super.key,
    required this.attendance,
    this.onDetails,
  });
  final Map<String, dynamic> attendance;
  final VoidCallback? onDetails;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final total = studentInt(attendance['totalSessions']);
    final value = attendance['attendancePercentage'];
    final percent = total > 0 && value is num
        ? value.toDouble().clamp(0.0, 100.0)
        : null;
    return Card(
      color: palette.surface,
      child: Padding(
        padding: const EdgeInsets.all(studentSpacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Overall attendance',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text('Recorded class sessions'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (percent != null)
                  SizedBox.square(
                    dimension: 82,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: percent / 100,
                          strokeWidth: 6,
                          color: palette.teal,
                          backgroundColor: palette.border,
                          semanticsLabel: 'Overall attendance',
                        ),
                        Center(
                          child: Text(
                            '${percent.toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (total == 0)
                  const Text('No attendance sessions recorded yet.')
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _AttendanceMetric(
                        label: 'Attended',
                        value: studentInt(
                          attendance['presentSessions'],
                        ).toString(),
                        color: palette.green,
                      ),
                      _AttendanceMetric(
                        label: 'Absent',
                        value: studentInt(
                          attendance['absentSessions'],
                        ).toString(),
                        color: palette.rose,
                      ),
                      _AttendanceMetric(
                        label: 'Sessions',
                        value: total.toString(),
                        color: palette.lightBlue,
                      ),
                    ],
                  ),
              ],
            ),
            if (onDetails != null)
              TextButton(
                onPressed: onDetails,
                child: const Text('View attendance'),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceMetric extends StatelessWidget {
  const _AttendanceMetric({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 86,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}
