import 'package:flutter/material.dart';
import '../../../../core/theme/student_theme.dart';
import '../../presentation/widgets/student_ui.dart';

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
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final bars = _signalBars(rssi);

    return StudentSurfaceCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      borderColor: submitted
          ? palette.info.withValues(alpha: 0.45)
          : expired
          ? palette.error.withValues(alpha: 0.3)
          : canMark
          ? palette.teal.withValues(alpha: 0.45)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: submitted
                      ? palette.lightBlue
                      : expired
                      ? palette.rose
                      : palette.lightTeal,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  submitted
                      ? Icons.mark_email_read_outlined
                      : expired
                      ? Icons.timer_off_outlined
                      : Icons.bluetooth_connected_rounded,
                  color: submitted
                      ? palette.info
                      : expired
                      ? palette.error
                      : palette.teal,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Session code',
                      style: StudentTypography.secondaryInfo.copyWith(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sessionCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StudentTypography.cardTitle.copyWith(
                        fontSize: 16.5,
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (rssi != null) ...[
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _SignalBars(bars: bars, palette: palette),
                    const SizedBox(height: 3),
                    Text(
                      '${rssi!} dBm',
                      style: StudentTypography.secondaryInfo.copyWith(
                        fontSize: 11,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: palette.field,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 15,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Ends: $endTime',
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.smartphone_rounded,
                  size: 14,
                  color: palette.textMuted,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    deviceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: expired || !canMark || isSubmitting || submitted
                ? null
                : onMark,
            style: FilledButton.styleFrom(
              backgroundColor: palette.button,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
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
        ],
      ),
    );
  }

  static int _signalBars(int? rssi) {
    if (rssi == null) return 0;
    if (rssi >= -60) return 4;
    if (rssi >= -72) return 3;
    if (rssi >= -85) return 2;
    return 1;
  }
}

class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.bars, required this.palette});

  final int bars;
  final StudentPalette palette;

  @override
  Widget build(BuildContext context) {
    final activeColor = bars >= 3
        ? palette.success
        : bars == 2
        ? palette.warning
        : palette.error;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 4; i++)
          Container(
            width: 3.5,
            height: 4.0 + i * 3.0,
            margin: const EdgeInsets.only(left: 2),
            decoration: BoxDecoration(
              color: i <= bars ? activeColor : palette.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
