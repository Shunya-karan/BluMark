import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const teacherSignature = Color(0xFF21C2BC);
const teacherSpacing = 16.0;
const teacherRadius = 16.0;
const teacherFontFamily = 'PlusJakartaSans';
const _teacherThemeKey = 'teacher_appearance';
const _storage = FlutterSecureStorage();

Future<ThemeMode> loadTeacherTheme() async {
  try {
    final value = await _storage.read(key: _teacherThemeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.light,
    );
  } on Exception {
    return ThemeMode.light;
  }
}

final initialTeacherTheme = Provider<ThemeMode>((ref) => ThemeMode.light);
final teacherThemeProvider =
    NotifierProvider<TeacherThemePreference, ThemeMode>(
      TeacherThemePreference.new,
    );

class TeacherThemePreference extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialTeacherTheme);

  Future<void> select(ThemeMode mode) async {
    await _storage.write(key: _teacherThemeKey, value: mode.name);
    state = mode;
  }
}

class TeacherTypography {
  const TeacherTypography._();

  static const TextStyle largePageTitle = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.2,
  );

  static const TextStyle greetingTitle = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.22,
  );

  static const TextStyle sectionHeading = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
  );

  static const TextStyle cardHeading = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 1.32,
  );

  static const TextStyle body = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static const TextStyle supporting = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.35,
  );

  static const TextStyle statMetric = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.7,
    height: 1.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle liveTimer = TextStyle(
    fontFamily: teacherFontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class TeacherPalette extends ThemeExtension<TeacherPalette> {
  const TeacherPalette(this.brightness);
  final Brightness brightness;

  bool get dark => brightness == Brightness.dark;

  // Exact design tokens
  Color get background =>
      dark ? const Color(0xFF0B1120) : const Color(0xFFEDF6F8);
  Color get surface =>
      dark ? const Color(0xFF111E2E) : const Color(0xFFFFFFFF);
  Color get elevatedSurface =>
      dark ? const Color(0xFF162A38) : const Color(0xFFFFFFFF);
  Color get secondarySurface =>
      dark ? const Color(0xFF162A38) : const Color(0xFFD9F3F0);
  Color get field =>
      dark ? const Color(0xFF0E1827) : const Color(0xFFF8FCFD);
  Color get active =>
      dark ? const Color(0xFF134E4A) : const Color(0xFFCCEEEA);

  // Typography
  Color get textPrimary =>
      dark ? const Color(0xFFF1F5F9) : const Color(0xFF102A43);
  Color get textSecondary =>
      dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get textMuted =>
      dark ? const Color(0xFF7D90A8) : const Color(0xFF64748B);

  // Borders & controls
  Color get border =>
      dark ? const Color(0xFF243746) : const Color(0xFFD4E5E8);
  Color get divider =>
      dark ? const Color(0xFF1E3040) : const Color(0xFFE4EFF2);
  Color get primaryAction =>
      dark ? const Color(0xFF0D9488) : const Color(0xFF0F766E);
  Color get brandAccent => teacherSignature;
  Color get deepOcean =>
      dark ? const Color(0xFF5EEAD4) : const Color(0xFF075985);
  Color get white => Colors.white;

  // Soft category tints
  Color get tealTint =>
      dark ? const Color(0xFF12383B) : const Color(0xFFE6F8F6);
  Color get blueTint =>
      dark ? const Color(0xFF152944) : const Color(0xFFEFF6FF);
  Color get greenTint =>
      dark ? const Color(0xFF123629) : const Color(0xFFECFDF5);
  Color get amberTint =>
      dark ? const Color(0xFF3A2B14) : const Color(0xFFFFFBEB);
  Color get redTint =>
      dark ? const Color(0xFF3D1B25) : const Color(0xFFFEF2F2);
  Color get indigoTint =>
      dark ? const Color(0xFF232245) : const Color(0xFFEEF2FF);
  Color get neutralTint =>
      dark ? const Color(0xFF1B2938) : const Color(0xFFF1F5F9);

  // Semantic foregrounds
  Color get success =>
      dark ? const Color(0xFF34D399) : const Color(0xFF059669);
  Color get warning =>
      dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
  Color get error =>
      dark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  Color get info =>
      dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
  Color get indigoAccent =>
      dark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
  Color get neutralAccent =>
      dark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

  LinearGradient get primaryGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xFF0B1120), Color(0xFF103D48), Color(0xFF134E4A)]
        : const [Color(0xFF075985), Color(0xFF0D9488), Color(0xFF21C2BC)],
  );

  LinearGradient get actionGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xFF0F3F4C), Color(0xFF0D9488)]
        : const [Color(0xFF075985), Color(0xFF0F766E)],
  );

  LinearGradient get canvasGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: dark
        ? [background, background]
        : const [Color(0xFFEDF6F8), Color(0xFFF4FAFB)],
  );

  List<BoxShadow> get cardShadow => dark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF102A43).withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];

  SystemUiOverlayStyle get systemOverlayStyle => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: surface,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  );

  static TeacherPalette of(BuildContext context) =>
      Theme.of(context).extension<TeacherPalette>() ??
      TeacherPalette(Theme.of(context).brightness);

  @override
  TeacherPalette copyWith({Brightness? brightness}) =>
      TeacherPalette(brightness ?? this.brightness);

  @override
  TeacherPalette lerp(covariant TeacherPalette? other, double t) =>
      other != null && t >= 0.5 ? other : this;
}

ThemeData teacherTheme(Brightness brightness) {
  final palette = TeacherPalette(brightness);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: teacherSignature,
        brightness: brightness,
      ).copyWith(
        primary: palette.primaryAction,
        onPrimary: Colors.white,
        secondary: palette.brandAccent,
        onSecondary: palette.dark ? const Color(0xFF0B1120) : Colors.white,
        secondaryContainer: palette.active,
        onSecondaryContainer: palette.textPrimary,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        onSurfaceVariant: palette.textSecondary,
        outline: palette.border,
        outlineVariant: palette.divider,
        error: palette.error,
        onError: Colors.white,
      );

  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(teacherRadius),
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: palette.border),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: teacherFontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    extensions: [palette],
    textTheme: TextTheme(
      displaySmall: TeacherTypography.statMetric.copyWith(
        color: palette.textPrimary,
      ),
      headlineMedium: TeacherTypography.largePageTitle.copyWith(
        color: palette.textPrimary,
      ),
      headlineSmall: TeacherTypography.greetingTitle.copyWith(
        color: palette.textPrimary,
      ),
      titleLarge: TeacherTypography.largePageTitle.copyWith(
        color: palette.textPrimary,
        fontSize: 22,
      ),
      titleMedium: TeacherTypography.cardHeading.copyWith(
        color: palette.textPrimary,
      ),
      titleSmall: TeacherTypography.sectionHeading.copyWith(
        color: palette.textPrimary,
        fontSize: 15,
      ),
      bodyLarge: TeacherTypography.body.copyWith(
        color: palette.textPrimary,
        fontSize: 15,
      ),
      bodyMedium: TeacherTypography.body.copyWith(
        color: palette.textPrimary,
      ),
      bodySmall: TeacherTypography.supporting.copyWith(
        color: palette.textSecondary,
      ),
      labelLarge: TeacherTypography.body.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TeacherTypography.supporting.copyWith(
        color: palette.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: TeacherTypography.supporting.copyWith(
        color: palette.textSecondary,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: palette.systemOverlayStyle,
      titleTextStyle: TeacherTypography.largePageTitle.copyWith(
        color: palette.textPrimary,
        fontSize: 22,
      ),
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: palette.dark ? 0 : 0.6,
      shadowColor: const Color(0xFF102A43).withValues(alpha: 0.06),
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(
      color: palette.divider,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.field,
      labelStyle: TeacherTypography.body.copyWith(color: palette.textSecondary),
      hintStyle: TeacherTypography.body.copyWith(color: palette.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: palette.brandAccent, width: 1.8),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: palette.error, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.primaryAction,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        textStyle: TeacherTypography.cardHeading.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.primaryAction,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.textPrimary,
        side: BorderSide(color: palette.border),
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.deepOcean,
        minimumSize: const Size(44, 44),
        textStyle: TeacherTypography.supporting.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.surface,
      selectedColor: palette.active,
      side: BorderSide(color: palette.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: TeacherTypography.supporting.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primaryAction;
          }
          return palette.surface;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return palette.textSecondary;
        }),
        side: WidgetStatePropertyAll(BorderSide(color: palette.border)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface,
      indicatorColor: palette.active,
      elevation: 0,
      height: 70,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor:
          palette.dark ? const Color(0xFF1E293B) : palette.textPrimary,
      contentTextStyle: TeacherTypography.body.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
