import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class MaterialCard extends StatelessWidget {
  const MaterialCard({
    super.key,
    required this.material,
    this.onOpen,
    this.opening = false,
  });
  final Map<String, dynamic> material;
  final VoidCallback? onOpen;
  final bool opening;
  @override
  Widget build(BuildContext context) {
    final subject = studentMap(studentMap(material['classSubject'])['subject']);
    final type = studentString(material['fileType'], 'File');
    final format = type.toLowerCase();
    final icon = switch (format) {
      _ when format.contains('pdf') => Icons.picture_as_pdf_outlined,
      _ when format.contains('word') || format.startsWith('doc') =>
        Icons.article_outlined,
      _
          when format.contains('presentation') ||
              format.contains('powerpoint') ||
              format.startsWith('ppt') =>
        Icons.slideshow_outlined,
      _
          when format.startsWith('image') ||
              ['png', 'jpg', 'jpeg', 'webp'].contains(format) =>
        Icons.image_outlined,
      _ => Icons.description_outlined,
    };
    final description = studentString(material['description']).trim();
    return Card(
      child: ListTile(
        onTap: onOpen,
        leading: CircleAvatar(
          backgroundColor: StudentPalette.of(context).lightTeal,
          child: Icon(icon, color: StudentPalette.of(context).teal),
        ),
        title: Text(
          studentString(material['title']),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            '${studentString(subject['name'], 'Study material')} · $type',
            if (description.isNotEmpty) description,
            if (material['createdAt'] != null)
              studentDate(material['createdAt']),
          ].join('\n'),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: opening
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Opening material',
                ),
              )
            : onOpen == null
            ? Text(
                studentDate(material['createdAt']),
                style: TextStyle(
                  color: StudentPalette.of(context).textMuted,
                  fontSize: 11,
                ),
              )
            : Icon(
                Icons.open_in_new_rounded,
                color: StudentPalette.of(context).teal,
              ),
      ),
    );
  }
}
