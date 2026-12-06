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
    final palette = StudentPalette.of(context);
    final subject = studentMap(studentMap(material['classSubject'])['subject']);
    final subjectName = studentDisplayName(
      studentString(subject['name'], 'Study material'),
    );
    final type = studentString(material['fileType'], 'File');
    final format = type.toLowerCase();
    final (icon, typeLabel, iconColor, iconBg) = switch (format) {
      _ when format.contains('pdf') => (
        Icons.picture_as_pdf_rounded,
        'PDF',
        palette.error,
        palette.rose,
      ),
      _ when format.contains('word') || format.startsWith('doc') => (
        Icons.article_rounded,
        'DOC',
        palette.blueAccent,
        palette.lightBlue,
      ),
      _
          when format.contains('presentation') ||
              format.contains('powerpoint') ||
              format.startsWith('ppt') => (
        Icons.slideshow_rounded,
        'PPT',
        palette.coralAccent,
        palette.coral,
      ),
      _
          when format.startsWith('image') ||
              ['png', 'jpg', 'jpeg', 'webp'].contains(format) => (
        Icons.image_rounded,
        'IMG',
        palette.indigoAccent,
        palette.lavender,
      ),
      _ => (
        Icons.description_rounded,
        type.toUpperCase().length <= 5 ? type.toUpperCase() : 'FILE',
        palette.teal,
        palette.lightTeal,
      ),
    };

    final description = studentString(material['description']).trim();
    final fileSize = material['fileSize'];
    final sizeLabel = fileSize is num && fileSize > 0
        ? _formatBytes(fileSize.toInt())
        : null;
    final uploadDate = material['createdAt'] != null
        ? studentDate(material['createdAt'])
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StudentSurfaceCard(
        padding: const EdgeInsets.all(15),
        radius: 18,
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: iconBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              typeLabel,
                              style: StudentTypography.secondaryInfo.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: iconColor,
                              ),
                            ),
                          ),
                          Text(
                            subjectName,
                            style: StudentTypography.secondaryInfo.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.teal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        studentString(material['title'], 'Untitled material'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: StudentTypography.cardTitle.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (opening)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        semanticsLabel: 'Opening material',
                      ),
                    ),
                  )
                else if (onOpen != null)
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: palette.secondarySurface.withValues(
                        alpha: palette.dark ? 0.65 : 0.7,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.download_rounded,
                      size: 19,
                      color: palette.primary,
                    ),
                  ),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: StudentTypography.body.copyWith(
                  fontSize: 13.5,
                  color: palette.textSecondary,
                ),
              ),
            ],
            if (uploadDate != null || sizeLabel != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (uploadDate != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: palette.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          uploadDate,
                          style: StudentTypography.secondaryInfo.copyWith(
                            fontSize: 11.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  if (sizeLabel != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.insert_drive_file_outlined,
                          size: 13,
                          color: palette.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          sizeLabel,
                          style: StudentTypography.secondaryInfo.copyWith(
                            fontSize: 11.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
