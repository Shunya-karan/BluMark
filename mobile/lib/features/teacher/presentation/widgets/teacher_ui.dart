import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/teacher_theme.dart';
import '../../providers/teacher_live_session_provider.dart';
import '../../providers/teacher_providers.dart';

Map<String, dynamic> teacherMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};

List<Map<String, dynamic>> teacherMaps(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : [];

String teacherString(Object? value, [String fallback = '']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int teacherInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse(teacherString(value)) ?? 0;

double teacherDouble(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(teacherString(value)) ?? 0.0;

const _acronyms = <String, String>{
  'AI': 'AI',
  'ML': 'ML',
  'DL': 'DL',
  'DS': 'DS',
  'CS': 'CS',
  'IT': 'IT',
  'DBMS': 'DBMS',
  'OS': 'OS',
  'CN': 'CN',
  'TOC': 'TOC',
  'IOT': 'IoT',
  'API': 'API',
  'BLE': 'BLE',
  'UI': 'UI',
  'UX': 'UX',
  'SQL': 'SQL',
  'NOSQL': 'NoSQL',
  'HTML': 'HTML',
  'CSS': 'CSS',
  'JS': 'JS',
  'TS': 'TS',
  'OOP': 'OOP',
  'DSA': 'DSA',
  'DAA': 'DAA',
  'SE': 'SE',
  'COA': 'COA',
  'CPU': 'CPU',
  'GPU': 'GPU',
  'NLP': 'NLP',
  'CV': 'CV',
  'AR': 'AR',
  'VR': 'VR',
  'XR': 'XR',
  'FY': 'FY',
  'SY': 'SY',
  'TY': 'TY',
  'FYCS': 'FYCS',
  'SYCS': 'SYCS',
  'TYCS': 'TYCS',
  'FYIT': 'FYIT',
  'SYIT': 'SYIT',
  'TYIT': 'TYIT',
  'BSC': 'BSc',
  'MSC': 'MSc',
  'BCA': 'BCA',
  'MCA': 'MCA',
  'BE': 'BE',
  'ME': 'ME',
  'BTECH': 'B.Tech',
  'MTECH': 'M.Tech',
  'PHD': 'PhD',
  'HOD': 'HOD',
  'I': 'I',
  'II': 'II',
  'III': 'III',
  'IV': 'IV',
  'V': 'V',
  'VI': 'VI',
  'VII': 'VII',
  'VIII': 'VIII',
  'IX': 'IX',
  'X': 'X',
};

const _minorWords = <String>{
  'of',
  'and',
  'in',
  'for',
  'to',
  'the',
  'with',
  'on',
  'at',
  'by',
  'from',
};

/// Presentation-layer safe capitalization for display names, subjects and classes
/// without mutating stored database records or damaging academic acronyms.
String teacherDisplayName(String raw) {
  final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (trimmed.isEmpty) return '';

  final words = trimmed.split(' ');
  final formatted = <String>[];
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (word.isEmpty) continue;

    final upper = word.toUpperCase();
    final acronym = _acronyms[upper];
    if (acronym != null) {
      formatted.add(acronym);
      continue;
    }

    if (RegExp(r'^[A-Z0-9\-_/]+$').hasMatch(word) &&
        RegExp(r'\d').hasMatch(word)) {
      formatted.add(word);
      continue;
    }

    final lower = word.toLowerCase();
    if (i > 0 && _minorWords.contains(lower)) {
      formatted.add(lower);
      continue;
    }

    if (word.contains('-')) {
      final parts = word.split('-').map((part) {
        if (part.isEmpty) return part;
        final partAcronym = _acronyms[part.toUpperCase()];
        if (partAcronym != null) return partAcronym;
        final p = part.toLowerCase();
        return p[0].toUpperCase() + p.substring(1);
      });
      formatted.add(parts.join('-'));
      continue;
    }

    formatted.add(lower[0].toUpperCase() + lower.substring(1));
  }
  return formatted.join(' ');
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String teacherDate(Object? value) {
  final date = _parseDateTime(value);
  if (date == null) return '—';
  final dd = date.day.toString().padLeft(2, '0');
  return '$dd ${_months[date.month - 1]} ${date.year}';
}

String teacherShortDate(Object? value) {
  final date = _parseDateTime(value);
  if (date == null) return '—';
  return '${_months[date.month - 1]} ${date.day}';
}

String teacherDateGroupLabel(Object? value) {
  final date = _parseDateTime(value);
  if (date == null) return 'Earlier';
  final now = DateTime.now();
  if (DateUtils.isSameDay(date, now)) return 'Today';
  final yesterday = now.subtract(const Duration(days: 1));
  if (DateUtils.isSameDay(date, yesterday)) return 'Yesterday';
  return teacherDate(date);
}

String teacherTime(Object? value) {
  if (value == null) return '—';
  final raw = value.toString().trim();
  if (raw.isEmpty) return '—';
  if (raw.contains('T')) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    return _formatHourMinute(dt.hour, dt.minute);
  }
  if (raw.contains(':')) {
    final parts = raw.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0');
    if (h != null && m != null) {
      return _formatHourMinute(h, m);
    }
  }
  final dt = _parseDateTime(value);
  if (dt == null) return raw;
  return _formatHourMinute(dt.hour, dt.minute);
}

String _formatHourMinute(int hour, int minute) {
  final period = hour >= 12 ? 'PM' : 'AM';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:${minute.toString().padLeft(2, '0')} $period';
}

String teacherRelativeTime(Object? value) {
  final date = _parseDateTime(value);
  if (date == null) return '—';
  final now = DateTime.now();
  final diff = now.difference(date);
  if (diff.isNegative) return teacherDate(date);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24 && DateUtils.isSameDay(date, now)) {
    return '${diff.inHours}h ago';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (DateUtils.isSameDay(date, yesterday)) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return teacherDate(date);
}

DateTime? _parseDateTime(Object? value) {
  if (value is DateTime) return value.toLocal();
  final raw = teacherString(value);
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

String teacherTimeGreeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String teacherFormatCountdown(Duration duration) {
  if (duration.isNegative) return '00:00';
  final hours = duration.inHours;
  final mins = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final secs = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '${hours.toString().padLeft(2, '0')}:$mins:$secs';
  }
  return '$mins:$secs';
}

String teacherFriendlyError(
  Object error, [
  String fallback = 'Something went wrong. Please try again.',
]) {
  if (error is ApiException) {
    final msg = error.message.trim();
    if (msg.isNotEmpty && !msg.contains('Exception') && !msg.contains('Dio')) {
      return msg;
    }
  }
  final raw = error.toString();
  if (raw.contains('Session has expired') || raw.contains('401')) {
    return 'Your session has expired. Please sign in again.';
  }
  if (raw.contains('SocketException') ||
      raw.contains('connectionError') ||
      raw.contains('Unable to reach the server')) {
    return 'Unable to reach the server. Check your connection and try again.';
  }
  if (raw.contains('Timeout') || raw.contains('timed out')) {
    return 'The request timed out. Please try again.';
  }
  if (raw.startsWith('ApiException: ')) {
    return raw.substring(14);
  }
  return fallback;
}

void showTeacherSnackBar(
  BuildContext context, {
  required String message,
  bool isError = false,
  bool isSuccess = false,
}) {
  final palette = TeacherPalette.of(context);
  final icon = isError
      ? Icons.error_outline_rounded
      : isSuccess
      ? Icons.check_circle_outline_rounded
      : Icons.info_outline_rounded;
  final accent = isError
      ? palette.error
      : isSuccess
      ? palette.success
      : palette.brandAccent;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: accent, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

Future<bool> showTeacherConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
  IconData? icon,
}) async {
  final palette = TeacherPalette.of(context);
  final accent = destructive ? palette.error : palette.primaryAction;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon != null
          ? Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: destructive ? palette.redTint : palette.tealTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: accent, size: 24),
            )
          : null,
      title: Text(
        title,
        style: TeacherTypography.sectionHeading.copyWith(
          color: palette.textPrimary,
        ),
      ),
      content: Text(
        message,
        style: TeacherTypography.body.copyWith(color: palette.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            minimumSize: const Size(88, 44),
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

class TeacherSurfaceCard extends StatelessWidget {
  const TeacherSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.radius = teacherRadius,
    this.onTap,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final br = BorderRadius.circular(radius);
    final inner = Padding(padding: padding, child: child);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? palette.surface,
        borderRadius: br,
        border: Border.all(
          color: borderColor ??
              palette.border.withValues(alpha: palette.dark ? 0.95 : 0.72),
          width: 0.9,
        ),
        boxShadow: elevated ? palette.cardShadow : null,
      ),
      child: ClipRRect(
        borderRadius: br,
        child: onTap == null
            ? inner
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: br,
                  onTap: onTap,
                  child: inner,
                ),
              ),
      ),
    );
  }
}

class TeacherGradientCard extends StatelessWidget {
  const TeacherGradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 20,
    this.gradient,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Gradient? gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final br = BorderRadius.circular(radius);
    final box = Container(
      decoration: BoxDecoration(
        gradient: gradient ?? palette.primaryGradient,
        borderRadius: br,
        boxShadow: palette.dark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF075985).withValues(alpha: 0.16),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: br,
                  child: Padding(padding: padding, child: child),
                ),
              ),
      ),
    );
    return box;
  }
}

class TeacherSectionHeading extends StatelessWidget {
  const TeacherSectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TeacherTypography.sectionHeading.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TeacherTypography.supporting.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(44, 40),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class TeacherMetricCard extends StatelessWidget {
  const TeacherMetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.tintColor,
    this.supporting,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final Color tintColor;
  final String? supporting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return TeacherSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tintColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TeacherTypography.supporting.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TeacherTypography.statMetric.copyWith(
              fontSize: 28,
              color: palette.textPrimary,
            ),
          ),
          if (supporting != null && supporting!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              supporting!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TeacherTypography.supporting.copyWith(
                fontSize: 11.5,
                color: palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class TeacherStatusBadge extends StatelessWidget {
  const TeacherStatusBadge({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;
  final bool compact;

  factory TeacherStatusBadge.attendance(
    BuildContext context,
    String status, {
    bool compact = false,
  }) {
    final palette = TeacherPalette.of(context);
    final upper = status.toUpperCase();
    return switch (upper) {
      'PRESENT' => TeacherStatusBadge(
        label: 'Present',
        foreground: palette.success,
        background: palette.greenTint,
        icon: Icons.check_circle_rounded,
        compact: compact,
      ),
      'LATE' => TeacherStatusBadge(
        label: 'Late',
        foreground: palette.warning,
        background: palette.amberTint,
        icon: Icons.schedule_rounded,
        compact: compact,
      ),
      'ABSENT' => TeacherStatusBadge(
        label: 'Absent',
        foreground: palette.error,
        background: palette.redTint,
        icon: Icons.cancel_rounded,
        compact: compact,
      ),
      'EXCUSED' => TeacherStatusBadge(
        label: 'Excused',
        foreground: palette.info,
        background: palette.blueTint,
        icon: Icons.verified_outlined,
        compact: compact,
      ),
      _ => TeacherStatusBadge(
        label: 'Unmarked',
        foreground: palette.neutralAccent,
        background: palette.neutralTint,
        icon: Icons.radio_button_unchecked_rounded,
        compact: compact,
      ),
    };
  }

  factory TeacherStatusBadge.session(
    BuildContext context,
    String status, {
    bool compact = false,
  }) {
    final palette = TeacherPalette.of(context);
    final upper = status.toUpperCase();
    return switch (upper) {
      'ACTIVE' => TeacherStatusBadge(
        label: 'Live',
        foreground: palette.success,
        background: palette.greenTint,
        icon: Icons.sensors_rounded,
        compact: compact,
      ),
      'COMPLETED' => TeacherStatusBadge(
        label: 'Completed',
        foreground: palette.primaryAction,
        background: palette.tealTint,
        icon: Icons.task_alt_rounded,
        compact: compact,
      ),
      'EXPIRED' => TeacherStatusBadge(
        label: 'Expired',
        foreground: palette.warning,
        background: palette.amberTint,
        icon: Icons.timer_off_outlined,
        compact: compact,
      ),
      'CANCELLED' => TeacherStatusBadge(
        label: 'Cancelled',
        foreground: palette.error,
        background: palette.redTint,
        icon: Icons.block_rounded,
        compact: compact,
      ),
      _ => TeacherStatusBadge(
        label: teacherDisplayName(upper),
        foreground: palette.neutralAccent,
        background: palette.neutralTint,
        compact: compact,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TeacherTypography.supporting.copyWith(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TeacherSearchField extends StatelessWidget {
  const TeacherSearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
    this.controller,
    this.onClear,
    this.value = '',
  });

  final String hintText;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final VoidCallback? onClear;
  final String value;

  @override
  Widget build(BuildContext context) {
    final showClear = (controller?.text.isNotEmpty ?? false) || value.isNotEmpty;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: showClear
            ? IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  controller?.clear();
                  onClear?.call();
                  onChanged('');
                },
              )
            : null,
      ),
    );
  }
}

class TeacherFilterChip extends StatelessWidget {
  const TeacherFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      selectedColor: palette.primaryAction,
      backgroundColor: palette.surface,
      side: BorderSide(
        color: selected ? palette.primaryAction : palette.border,
      ),
      labelStyle: TeacherTypography.supporting.copyWith(
        color: selected ? Colors.white : palette.textPrimary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
      ),
    );
  }
}

class TeacherAvatar extends StatelessWidget {
  const TeacherAvatar({
    super.key,
    required this.name,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
    this.onTap,
  });

  final String name;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final VoidCallback? onTap;

  static String initialsFor(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return 'T';
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    final circle = CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? palette.secondarySurface,
      child: Text(
        initialsFor(name),
        style: TextStyle(
          fontFamily: teacherFontFamily,
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w700,
          color: foregroundColor ?? palette.primaryAction,
        ),
      ),
    );
    if (onTap == null) return circle;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: circle,
    );
  }
}

class TeacherSkeletonBox extends StatelessWidget {
  const TeacherSkeletonBox({
    super.key,
    this.height = 88,
    this.width = double.infinity,
    this.radius = 16,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: palette.dark
            ? palette.elevatedSurface
            : palette.border.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class TeacherListSkeleton extends StatelessWidget {
  const TeacherListSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, _) => const TeacherSkeletonBox(height: 92),
    );
  }
}

class TeacherEmptyState extends StatelessWidget {
  const TeacherEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return TeacherSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: palette.tealTint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: palette.primaryAction),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TeacherTypography.cardHeading.copyWith(
              fontSize: 17,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TeacherTypography.body.copyWith(color: palette.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class TeacherErrorState extends StatelessWidget {
  const TeacherErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return TeacherSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      borderColor: palette.error.withValues(alpha: 0.35),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: palette.redTint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.cloud_off_rounded,
              size: 26,
              color: palette.error,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Unable to load data',
            textAlign: TextAlign.center,
            style: TeacherTypography.cardHeading.copyWith(
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TeacherTypography.body.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// Compact banner shown across Teacher workspace screens whenever a live
/// attendance session is active (either in memory or recovered from backend).
class TeacherResumeSessionBanner extends ConsumerWidget {
  const TeacherResumeSessionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(teacherLiveBleSessionProvider);
    final backendActive = ref.watch(teacherActiveBackendSessionProvider).asData?.value;

    String? sessionId;
    String className = '';
    String subjectName = '';
    String statusLine = '';
    bool advertising = false;

    if (live.hasActiveSession) {
      sessionId = live.sessionId;
      className = live.className ?? 'Class';
      subjectName = live.subjectName ?? 'Subject';
      advertising = live.isGenuinelyAdvertising;
      final remaining = live.expiresAt?.difference(DateTime.now());
      final timeLeft = remaining != null && !remaining.isNegative
          ? '${teacherFormatCountdown(remaining)} left'
          : 'Live';
      statusLine = advertising
          ? 'Bluetooth advertising · $timeLeft'
          : '${live.statusMessage} · $timeLeft';
    } else if (backendActive != null) {
      sessionId = backendActive['id']?.toString();
      final cs = teacherMap(backendActive['classSubject']);
      final sub = teacherMap(cs['subject']);
      final cls = teacherMap(cs['schoolClass']);
      final div = teacherString(cls['division']);
      className = div.isNotEmpty
          ? '${teacherDisplayName(teacherString(cls['name'], 'Class'))} ($div)'
          : teacherDisplayName(teacherString(cls['name'], 'Class'));
      subjectName = teacherDisplayName(teacherString(sub['name'], 'Subject'));
      final expires = DateTime.tryParse(
        backendActive['expiresAt']?.toString() ?? '',
      )?.toLocal();
      final remaining = expires?.difference(DateTime.now());
      final timeLeft = remaining != null && !remaining.isNegative
          ? '${teacherFormatCountdown(remaining)} left'
          : 'Active';
      statusLine = 'Active on server · $timeLeft · Tap to resume';
    }

    if (sessionId == null || sessionId.isEmpty) {
      return const SizedBox.shrink();
    }

    final palette = TeacherPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TeacherSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: palette.tealTint,
        borderColor: palette.brandAccent.withValues(alpha: 0.6),
        onTap: () => context.push('/teacher/attendance/active/$sessionId'),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: advertising
                    ? palette.primaryAction
                    : palette.secondarySurface,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                advertising
                    ? Icons.bluetooth_searching_rounded
                    : Icons.sensors_rounded,
                size: 20,
                color: advertising ? Colors.white : palette.primaryAction,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Resume live session · $subjectName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.cardHeading.copyWith(
                      fontSize: 14,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$className · $statusLine',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: palette.primaryAction,
            ),
          ],
        ),
      ),
    );
  }
}

class TeacherSubpageScaffold extends StatelessWidget {
  const TeacherSubpageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.floatingActionButton,
    this.bottomNavigationBar,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final palette = TeacherPalette.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        titleSpacing: 4,
        title: subtitle == null
            ? Text(
                title,
                style: TeacherTypography.largePageTitle.copyWith(
                  fontSize: 21,
                  color: palette.textPrimary,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.cardHeading.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TeacherTypography.supporting.copyWith(
                      fontSize: 11.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
        actions: actions,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvasGradient),
        child: body,
      ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
