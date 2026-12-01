import 'package:flutter/material.dart';

bool isCompactPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 400;

EdgeInsets pageInsets(BuildContext context, {double regular = 24}) =>
    EdgeInsets.all(isCompactPhone(context) ? 12 : regular);

/// Lets controls and statistics grow to additional rows at larger text sizes.
class ResponsiveTiles extends StatelessWidget {
  const ResponsiveTiles({
    super.key,
    required this.children,
    required this.minWidth,
    this.spacing = 8,
  });

  final List<Widget> children;
  final double minWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns =
            ((bounds.maxWidth + spacing) / (minWidth * scale + spacing))
                .floor()
                .clamp(1, children.length);
        final width = (bounds.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}
