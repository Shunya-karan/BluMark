import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context) {
    final initials = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0])
        .join()
        .toUpperCase();
    return Center(
      child: Column(
        children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: StudentPalette.of(context).lightBlue,
            child: Text(
              initials,
              style: TextStyle(
                color: StudentPalette.of(context).primary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            style: TextStyle(
              color: StudentPalette.of(context).textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
