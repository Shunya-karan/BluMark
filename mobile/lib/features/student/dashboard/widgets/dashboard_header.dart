import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';

class DashboardHeader extends StatelessWidget {
  const DashboardHeader({super.key, required this.name, this.details = ''});
  final String name;
  final String details;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(studentSpacing),
      decoration: BoxDecoration(
        gradient: StudentPalette.of(context).header,
        borderRadius: BorderRadius.circular(studentRadius),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.asset(
                    'assets/images/logo.png',
                    width: 38,
                    height: 38,
                  ),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BluMark',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'STUDENT',
                      style: TextStyle(fontSize: 10, letterSpacing: 1.2),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(greeting),
            Text(
              name,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            if (details.isNotEmpty) Text(details),
          ],
        ),
      ),
    );
  }
}
