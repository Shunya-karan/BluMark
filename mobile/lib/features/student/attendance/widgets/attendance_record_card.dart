import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class AttendanceRecordCard extends StatelessWidget {
  const AttendanceRecordCard({super.key, required this.record});
  final Map<String, dynamic> record;
  @override
  Widget build(BuildContext context) {
    final status = studentString(record['status']);
    final palette = StudentPalette.of(context);
    final (label, color, icon) = switch (status) {
      'PRESENT' => ('Present', palette.success, Icons.check_rounded),
      'ABSENT' => ('Absent', palette.error, Icons.close_rounded),
      'LATE' => ('Late', palette.warning, Icons.schedule),
      'EXCUSED' => ('Excused', palette.primary, Icons.info_outline),
      _ => ('Unknown', palette.textMuted, Icons.help_outline),
    };
    final subject = studentMap(record['subject']);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: .12),
          child: Icon(icon, color: color),
        ),
        title: Text(
          studentString(subject['name'], 'Class'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(studentDate(record['date'])),
        trailing: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
