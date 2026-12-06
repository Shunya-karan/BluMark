import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

class ProfileInfoItem {
  const ProfileInfoItem({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
}

class ProfileInformationCard extends StatelessWidget {
  const ProfileInformationCard({
    super.key,
    this.rows,
    this.items,
  });

  final Map<String, String>? rows;
  final List<ProfileInfoItem>? items;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final resolved =
        items ??
        (rows?.entries
                .map(
                  (e) => ProfileInfoItem(
                    icon: Icons.info_outline_rounded,
                    label: e.key,
                    value: e.value,
                  ),
                )
                .toList() ??
            const []);

    return StudentSurfaceCard(
      padding: EdgeInsets.zero,
      radius: 18,
      child: Column(
        children: [
          for (var i = 0; i < resolved.length; i++) ...[
            _InfoRowTile(item: resolved[i], palette: palette),
            if (i < resolved.length - 1)
              const Divider(height: 1, indent: 52, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

class _InfoRowTile extends StatelessWidget {
  const _InfoRowTile({required this.item, required this.palette});

  final ProfileInfoItem item;
  final StudentPalette palette;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: palette.secondarySurface.withValues(
                alpha: palette.dark ? 0.65 : 0.6,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(item.icon, size: 18, color: palette.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: StudentTypography.secondaryInfo.copyWith(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.value,
                  style: StudentTypography.body.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (item.onTap != null) ...[
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );

    if (item.onTap == null) return content;
    return InkWell(onTap: item.onTap, child: content);
  }
}
