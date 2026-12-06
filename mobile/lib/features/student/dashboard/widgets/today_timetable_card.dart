import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class TodayTimetableCard extends StatelessWidget {
  const TodayTimetableCard({super.key, required this.slot});
  final Map<String, dynamic> slot;
  @override
  Widget build(BuildContext context) {
    final subject = studentMap(slot['subject']);
    final teacher = studentMap(slot['teacher']);
    final palette = StudentPalette.of(context);
    final occurrence = DateTime.tryParse(
      studentString(slot['nextOccurrence']),
    )?.toLocal();
    final room = studentString(slot['room']);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: palette.lavender,
          child: Icon(Icons.schedule_rounded, color: palette.primary),
        ),
        title: Text(
          studentString(subject['name'], 'Class'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            if (occurrence != null)
              DateUtils.isSameDay(occurrence, DateTime.now())
                  ? 'Today'
                  : studentDate(occurrence),
            '${studentTime(slot['startTime'])} – ${studentTime(slot['endTime'])}',
            if (studentString(teacher['fullName']).isNotEmpty)
              studentString(teacher['fullName']),
            if (room.isNotEmpty) room,
          ].join(' · '),
        ),
      ),
    );
  }
}
