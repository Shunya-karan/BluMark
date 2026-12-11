import 'package:flutter/material.dart';

class NavigationDrawerProfile extends StatelessWidget {
  const NavigationDrawerProfile({
    super.key,
    required this.avatar,
    required this.name,
    required this.details,
    required this.gradient,
    required this.nameStyle,
    required this.detailStyle,
    required this.onViewProfile,
  });

  final Widget avatar;
  final String name;
  final List<String> details;
  final Gradient gradient;
  final TextStyle nameStyle;
  final TextStyle detailStyle;
  final VoidCallback onViewProfile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ExcludeSemantics(child: avatar),
              const _DrawerLogo(),
            ],
          ),
          const SizedBox(height: 10),
          Text(name, style: nameStyle.copyWith(color: Colors.white)),
          for (final detail in details)
            if (detail.isNotEmpty)
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: detailStyle.copyWith(color: Colors.white),
              ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: EdgeInsets.zero,
              alignment: AlignmentDirectional.centerStart,
            ),
            onPressed: onViewProfile,
            child: const Text('View profile'),
          ),
        ],
      ),
    );
  }
}

class _DrawerLogo extends StatelessWidget {
  const _DrawerLogo();

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      key: const ValueKey('drawer-logo'),
      dimension: 36,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ColoredBox(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Image.asset(
              'assets/images/logo2.png',
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}
