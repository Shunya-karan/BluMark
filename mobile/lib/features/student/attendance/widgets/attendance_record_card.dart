import 'package:go_router/go_router.dart';
import '../../../attendance_corrections/correction_screens.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class AttendanceRecordCard extends StatelessWidget {
  const AttendanceRecordCard({super.key, required this.record});

  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final status = studentString(record['status']).toUpperCase();
    final (label, fg, bg, icon) = switch (status) {
      'PRESENT' => (
        'Present',
        palette.success,
        palette.green,
        Icons.check_circle_rounded,
      ),
      'ABSENT' => ('Absent', palette.error, palette.rose, Icons.cancel_rounded),
      'LATE' => (
        'Late',
        palette.warning,
        palette.amber,
        Icons.schedule_rounded,
      ),
      'EXCUSED' => (
        'Excused',
        palette.info,
        palette.lightBlue,
        Icons.verified_outlined,
      ),
      _ => (
        'Pending',
        palette.textMuted,
        palette.field,
        Icons.help_outline_rounded,
      ),
    };

    final subject = studentMap(record['subject']);
    final teacher = studentMap(record['teacher']);
    final time = studentTime(record['startTime']);
    final date = studentDate(record['date']);
    final subjectName = studentDisplayName(
      studentString(subject['name'], 'Class session'),
    );
    final teacherName = teacher['fullName'] != null
        ? studentDisplayName(studentString(teacher['fullName']))
        : '';

    final metadata = [
      date,
      if (time != '—') time,
      if (teacherName.isNotEmpty) teacherName,
    ].join(' · ');

    final correction = studentMap(record['correction']);
    final canRequest =
        (record['correctionOptions'] as List?)?.isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _recordRow(palette, fg, bg, icon, subjectName, metadata, label),
        if (correction.isNotEmpty || canRequest)
          Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 4),
            child: TextButton(
              onPressed: () {
                if (correction.isNotEmpty) {
                  context.push(
                    '/student/attendance/correction-requests/${studentString(correction['id'])}',
                  );
                } else {
                  context.push(
                    '/student/attendance/correction-new',
                    extra: record,
                  );
                }
              },
              child: Text(
                correction.isEmpty
                    ? 'Request correction'
                    : 'Request: ${correctionStatus(correction['status'])}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _recordRow(
    StudentPalette palette,
    Color fg,
    Color bg,
    IconData icon,
    String subjectName,
    String metadata,
    String label,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: fg, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subjectName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.cardTitle.copyWith(
                    fontSize: 14.5,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  metadata,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StudentTypography.secondaryInfo.copyWith(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: fg.withValues(alpha: 0.25)),
            ),
            child: Text(
              label,
              style: StudentTypography.secondaryInfo.copyWith(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
