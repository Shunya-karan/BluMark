import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/student_theme.dart';

Map<String, dynamic> studentMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};

List<Map<String, dynamic>> studentMaps(Object? value) => value is List
    ? value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : [];

String studentString(Object? value, [String fallback = '']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int studentInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse(studentString(value)) ?? 0;

double studentDouble(Object? value) => value is num
    ? value.toDouble()
    : double.tryParse(studentString(value)) ?? 0.0;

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
  'BSC': 'BSc',
  'MSC': 'MSc',
  'BCA': 'BCA',
  'MCA': 'MCA',
  'BE': 'BE',
  'ME': 'ME',
  'BTECH': 'B.Tech',
  'MTECH': 'M.Tech',
  'PHD': 'PhD',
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

/// Safely formats display names and academic titles (e.g. "karan yadav" ->
/// "Karan Yadav", "ARTIFICIAL INTELLIGENCE" -> "Artificial Intelligence")
/// without altering database records or corrupting academic acronyms.
String studentDisplayName(String raw) {
  final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (trimmed.isEmpty) return '';

  final words = trimmed.split(' ');
  final formatted = <String>[];
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (word.isEmpty) continue;

    // Keep tokens with digits/codes like CS-301 or Room-403 intact if mixed,
    // or capitalize simple hyphenated segments.
    final upper = word.toUpperCase();
    final acronym = _acronyms[upper];
    if (acronym != null) {
      formatted.add(acronym);
      continue;
    }

    // Preserve explicit codes like CS101 or A1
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

String studentDate(Object? value) {
  final date = _parseLocalDate(value);
  if (date == null) return '—';
  final dd = date.day.toString().padLeft(2, '0');
  return '$dd ${_months[date.month - 1]} ${date.year}';
}

String studentShortDate(Object? value) {
  final date = _parseLocalDate(value);
  if (date == null) return '—';
  return '${_months[date.month - 1]} ${date.day}';
}

String studentDateGroupLabel(Object? value) {
  final date = _parseLocalDate(value);
  if (date == null) return 'Unknown date';
  final now = DateTime.now();
  if (DateUtils.isSameDay(date, now)) return 'Today';
  final yesterday = now.subtract(const Duration(days: 1));
  if (DateUtils.isSameDay(date, yesterday)) return 'Yesterday';
  return studentDate(date);
}

String studentRelativeTime(Object? value) {
  final date = _parseLocalDate(value);
  if (date == null) return '—';
  final now = DateTime.now();
  final diff = now.difference(date);
  if (diff.isNegative) return studentDate(date);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24 && DateUtils.isSameDay(date, now)) {
    return '${diff.inHours}h ago';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (DateUtils.isSameDay(date, yesterday)) {
    return 'Yesterday';
  }
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return studentDate(date);
}

String studentTime(Object? value) {
  final date = _parseLocalDate(value);
  if (date == null) return '—';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
}

DateTime? _parseLocalDate(Object? value) {
  if (value is DateTime) return value.toLocal();
  final parsed = DateTime.tryParse(studentString(value));
  return parsed?.toLocal();
}

String studentFriendlyError(Object error, [String fallback = 'Something went wrong. Please try again.']) {
  if (error is ApiException) {
    final msg = error.message.trim();
    if (msg.isNotEmpty && !msg.contains('Exception') && !msg.contains('Dio')) {
      return msg;
    }
  }
  final raw = error.toString();
  if (raw.contains('SocketException') || raw.contains('connection')) {
    return 'Unable to connect. Check your internet connection and try again.';
  }
  if (raw.contains('Timeout')) {
    return 'The request timed out. Please try again.';
  }
  return fallback;
}

void showStudentSnackBar(
  BuildContext context, {
  required String message,
  bool isError = false,
  bool isSuccess = false,
}) {
  final palette = StudentPalette.of(context);
  final icon = isError
      ? Icons.error_outline_rounded
      : isSuccess
      ? Icons.check_circle_outline_rounded
      : Icons.info_outline_rounded;
  final accent = isError
      ? palette.error
      : isSuccess
      ? palette.success
      : studentSignature;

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

class StudentScaleTap extends StatefulWidget {
  const StudentScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(studentRadius)),
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;

  @override
  State<StudentScaleTap> createState() => _StudentScaleTapState();
}

class _StudentScaleTapState extends State<StudentScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _pressed && !disableAnimations ? 0.98 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: widget.borderRadius,
          onTap: widget.onTap,
          onHighlightChanged: widget.onTap == null
              ? null
              : (highlighted) => setState(() => _pressed = highlighted),
          child: widget.child,
        ),
      ),
    );
  }
}

class StudentSurfaceCard extends StatelessWidget {
  const StudentSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.radius = studentRadius,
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
    final palette = StudentPalette.of(context);
    final br = BorderRadius.circular(radius);
    final inner = Padding(padding: padding, child: child);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? palette.surface,
        borderRadius: br,
        border: Border.all(
          color: borderColor ?? palette.border.withValues(alpha: palette.dark ? 0.9 : 0.65),
          width: 0.9,
        ),
        boxShadow: elevated ? palette.cardShadow : null,
      ),
      child: ClipRRect(
        borderRadius: br,
        child: onTap == null
            ? inner
            : StudentScaleTap(borderRadius: br, onTap: onTap, child: inner),
      ),
    );
  }
}

class StudentPage extends StatelessWidget {
  const StudentPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.showBack = false,
    this.showAppBar = true,
    this.hasBottomNav,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final bool showBack;
  final bool showAppBar;
  final bool? hasBottomNav;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final inShell = hasBottomNav ?? !showBack;
    final bottomPad = inShell ? bottomInset + 24.0 : bottomInset + 28.0;

    return Scaffold(
      backgroundColor: palette.background,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.canvas),
        child: SafeArea(
          bottom: !inShell,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (showAppBar)
                SliverAppBar(
                  pinned: true,
                  automaticallyImplyLeading: false,
                  backgroundColor: palette.background.withValues(alpha: 0.95),
                  surfaceTintColor: Colors.transparent,
                  leading: showBack
                      ? IconButton(
                          tooltip: 'Back',
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: () => Navigator.of(context).maybePop(),
                        )
                      : null,
                  titleSpacing: showBack ? 4 : 20,
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StudentTypography.largePageTitle.copyWith(
                          color: palette.textPrimary,
                          fontSize: showBack ? 21 : 25,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StudentTypography.secondaryInfo.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  actions: [
                    ...actions,
                    if (actions.isNotEmpty) const SizedBox(width: 8),
                  ],
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, showAppBar ? 8 : 12, 16, bottomPad),
                sliver: SliverToBoxAdapter(child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StudentAsyncPage extends StatelessWidget {
  const StudentAsyncPage({
    super.key,
    required this.value,
    required this.onRefresh,
    required this.builder,
    this.skeleton,
    this.errorTitle,
  });

  final AsyncValue<Map<String, dynamic>> value;
  final Future<void> Function() onRefresh;
  final Widget Function(Map<String, dynamic>) builder;
  final Widget? skeleton;
  final String? errorTitle;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return value.when(
      loading: () =>
          skeleton ??
          Scaffold(
            backgroundColor: palette.background,
            body: const StudentListSkeleton(),
          ),
      error: (error, stackTrace) => Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: StudentErrorRetry(
            title: errorTitle,
            message: studentFriendlyError(
              error,
              'We could not load this information right now.',
            ),
            onRetry: onRefresh,
          ),
        ),
      ),
      data: (data) => RefreshIndicator(
        color: palette.teal,
        backgroundColor: palette.surface,
        onRefresh: onRefresh,
        child: builder(data),
      ),
    );
  }
}

class StudentSkeletonBox extends StatefulWidget {
  const StudentSkeletonBox({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.radius = 10,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  State<StudentSkeletonBox> createState() => _StudentSkeletonBoxState();
}

class _StudentSkeletonBoxState extends State<StudentSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    final baseColor = palette.dark
        ? const Color(0xff1e293b)
        : const Color(0xffdbe8ec);
    final highlightColor = palette.dark
        ? const Color(0xff29384e)
        : const Color(0xffeaf3f6);

    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: Color.lerp(baseColor, highlightColor, _controller.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class StudentListSkeleton extends StatelessWidget {
  const StudentListSkeleton({super.key, this.itemCount = 5});
  final int itemCount;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) {
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StudentSkeletonBox(height: 28, width: 170, radius: 8),
              SizedBox(height: 8),
              StudentSkeletonBox(height: 14, width: 220, radius: 6),
              SizedBox(height: 8),
            ],
          );
        }
        return StudentSurfaceCard(
          child: Row(
            children: const [
              StudentSkeletonBox(height: 44, width: 44, radius: 12),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StudentSkeletonBox(height: 15, width: 160),
                    SizedBox(height: 8),
                    StudentSkeletonBox(height: 12, width: 110),
                  ],
                ),
              ),
              SizedBox(width: 12),
              StudentSkeletonBox(height: 24, width: 64, radius: 12),
            ],
          ),
        );
      },
    ),
  );
}

class StudentDashboardSkeleton extends StatelessWidget {
  const StudentDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        Row(
          children: [
            StudentSkeletonBox(height: 36, width: 36, radius: 10),
            SizedBox(width: 10),
            StudentSkeletonBox(height: 22, width: 100),
            Spacer(),
            StudentSkeletonBox(height: 36, width: 36, radius: 18),
            SizedBox(width: 8),
            StudentSkeletonBox(height: 36, width: 36, radius: 18),
          ],
        ),
        SizedBox(height: 14),
        StudentSkeletonBox(height: 112, radius: 20),
        SizedBox(height: 14),
        StudentSkeletonBox(height: 156, radius: 20),
        SizedBox(height: 14),
        StudentSkeletonBox(height: 70, radius: 18),
        SizedBox(height: 20),
        StudentSkeletonBox(height: 20, width: 120),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: StudentSkeletonBox(height: 86, radius: 16)),
            SizedBox(width: 8),
            Expanded(child: StudentSkeletonBox(height: 86, radius: 16)),
            SizedBox(width: 8),
            Expanded(child: StudentSkeletonBox(height: 86, radius: 16)),
            SizedBox(width: 8),
            Expanded(child: StudentSkeletonBox(height: 86, radius: 16)),
          ],
        ),
      ],
    ),
  );
}

class StudentEmptyCard extends StatelessWidget {
  const StudentEmptyCard({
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
    final palette = StudentPalette.of(context);
    return StudentSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: palette.secondarySurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 28, color: palette.teal),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: StudentTypography.cardTitle.copyWith(
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: StudentTypography.body.copyWith(
                color: palette.textSecondary,
                fontSize: 13.5,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class StudentErrorRetry extends StatelessWidget {
  const StudentErrorRetry({
    super.key,
    required this.onRetry,
    this.title,
    this.message,
  });

  final Future<void> Function() onRetry;
  final String? title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: StudentSurfaceCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: palette.rose,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.cloud_off_rounded,
                  color: palette.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title ?? 'Unable to load',
                textAlign: TextAlign.center,
                style: StudentTypography.cardTitle.copyWith(
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message ?? 'We could not load this information right now.',
                textAlign: TextAlign.center,
                style: StudentTypography.body.copyWith(
                  color: palette.textSecondary,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StudentSectionTitle extends StatelessWidget {
  const StudentSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StudentPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: StudentTypography.sectionHeading.copyWith(
                    color: palette.textPrimary,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    style: StudentTypography.secondaryInfo.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onTap,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}
