import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class SubjectCard extends StatelessWidget {
  const SubjectCard({
    super.key,
    required this.subject,
    this.attendanceSummary,
    this.onOpenMaterials,
  });

  final Map<String, dynamic> subject;
  final Map<String, dynamic>? attendanceSummary;
  final VoidCallback? onOpenMaterials;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final data = studentMap(subject['subject']);
    final teacher = studentMap(subject['teacher']);
    final schoolClass = studentMap(subject['schoolClass']);

    final name = studentDisplayName(studentString(data['name'], 'Subject'));
    final code = studentString(data['code']);
    final teacherName = studentDisplayName(
      studentString(teacher['fullName'], 'Teacher unavailable'),
    );
    final className = studentDisplayName(studentString(schoolClass['name']));

    final (icon, iconColor, iconBg) = _subjectVisual(name, palette);
    final totalSessions = attendanceSummary == null
        ? 0
        : studentInt(attendanceSummary!['totalSessions']);
    final attendedSessions = attendanceSummary == null
        ? 0
        : studentInt(attendanceSummary!['presentSessions']);
    final pct = attendanceSummary != null && totalSessions > 0
        ? (attendanceSummary!['attendancePercentage'] as num? ?? 0)
              .toDouble()
              .clamp(0.0, 100.0)
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StudentSurfaceCard(
        padding: const EdgeInsets.all(16),
        radius: 18,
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
                          if (code.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: iconBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                code,
                                style: StudentTypography.secondaryInfo.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: iconColor,
                                ),
                              ),
                            ),
                          if (className.isNotEmpty)
                            Text(
                              className,
                              style: StudentTypography.secondaryInfo.copyWith(
                                fontSize: 11.5,
                                color: palette.textMuted,
                              ),
                            ),
                        ],
                      ),
                      if (code.isNotEmpty || className.isNotEmpty)
                        const SizedBox(height: 5),
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: StudentTypography.cardTitle.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 14,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              teacherName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StudentTypography.secondaryInfo.copyWith(
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (pct != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Attendance · $attendedSessions of $totalSessions attended',
                      style: StudentTypography.secondaryInfo.copyWith(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 1)}%',
                    style: StudentTypography.secondaryInfo.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.teal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: pct / 100,
                  minHeight: 6,
                  color: palette.teal,
                  backgroundColor: palette.border,
                ),
              ),
            ],
            if (onOpenMaterials != null) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onOpenMaterials,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.folder_copy_outlined, size: 16),
                  label: const Text('Study materials'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static (IconData, Color, Color) _subjectVisual(
    String name,
    StudentPalette palette,
  ) {
    final lower = name.toLowerCase();
    if (lower.contains('intelligence') ||
        lower.contains('ai') ||
        lower.contains('machine')) {
      return (Icons.psychology_rounded, palette.indigoAccent, palette.lavender);
    }
    if (lower.contains('data') ||
        lower.contains('database') ||
        lower.contains('sql')) {
      return (Icons.storage_rounded, palette.teal, palette.lightTeal);
    }
    if (lower.contains('network') ||
        lower.contains('security') ||
        lower.contains('cloud')) {
      return (Icons.hub_rounded, palette.blueAccent, palette.lightBlue);
    }
    if (lower.contains('math') ||
        lower.contains('stat') ||
        lower.contains('calc')) {
      return (Icons.functions_rounded, palette.coralAccent, palette.coral);
    }
    if (lower.contains('software') ||
        lower.contains('program') ||
        lower.contains('web') ||
        lower.contains('computer')) {
      return (Icons.code_rounded, palette.blueAccent, palette.lightBlue);
    }
    return (Icons.menu_book_rounded, palette.teal, palette.lightTeal);
  }
}
