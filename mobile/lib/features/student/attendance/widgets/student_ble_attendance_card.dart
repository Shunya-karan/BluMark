import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';

class StudentBleAttendanceCard extends StatelessWidget {
  const StudentBleAttendanceCard({
    super.key,
    required this.sessionCode,
    required this.deviceName,
    required this.rssi,
    required this.endTime,
    required this.expired,
    required this.isSubmitting,
    required this.submitted,
    required this.canMark,
    required this.onMark,
  });

  final String sessionCode;
  final String deviceName;
  final int? rssi;
  final String endTime;
  final bool expired;
  final bool isSubmitting;
  final bool submitted;
  final bool canMark;
  final VoidCallback onMark;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: StudentPalette.of(context).surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: StudentPalette.of(context).border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: StudentPalette.of(context).lightBlue,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.bluetooth_connected_rounded,
                  color: StudentPalette.of(context).primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Session code',
                      style: TextStyle(
                        color: StudentPalette.of(context).textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sessionCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: StudentPalette.of(context).textPrimary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              if (rssi != null)
                Text(
                  '${rssi!} dBm',
                  style: TextStyle(
                    color: StudentPalette.of(context).textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 17,
                color: StudentPalette.of(context).textSecondary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Ends: $endTime',
                  style: TextStyle(
                    color: StudentPalette.of(context).textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                deviceName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: StudentPalette.of(context).textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: expired || !canMark || isSubmitting || submitted
                  ? null
                  : onMark,
              style: FilledButton.styleFrom(
                backgroundColor: StudentPalette.of(context).button,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      submitted
                          ? 'Attendance Sent'
                          : expired
                          ? 'Session Expired'
                          : canMark
                          ? 'Mark Attendance'
                          : 'Rescan to Mark',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}
