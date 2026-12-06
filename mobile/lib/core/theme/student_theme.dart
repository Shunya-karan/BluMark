import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const studentSignature = Color(0xff21c2bc);
const studentSpacing = 16.0;
const studentRadius = 16.0;
const studentFontFamily = 'PlusJakartaSans';
const _themeKey = 'student_appearance';
const _storage = FlutterSecureStorage();

Future<ThemeMode> loadStudentTheme() async {
  try {
    final value = await _storage.read(key: _themeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.light,
    );
  } on Exception {
    return ThemeMode.light;
  }
}

final initialStudentTheme = Provider<ThemeMode>((ref) => ThemeMode.light);
final studentThemeProvider =
    NotifierProvider<StudentThemePreference, ThemeMode>(
      StudentThemePreference.new,
    );

class StudentThemePreference extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialStudentTheme);

  Future<void> select(ThemeMode mode) async {
    await _storage.write(key: _themeKey, value: mode.name);
    state = mode;
  }
}

class StudentTypography {
  const StudentTypography._();

  static const TextStyle largePageTitle = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.2,
  );

  static const TextStyle studentName = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.22,
  );

  static const TextStyle sectionHeading = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
  );

  static const TextStyle cardTitle = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 1.32,
  );

  static const TextStyle body = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static const TextStyle secondaryInfo = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.35,
  );

  static const TextStyle numericMetric = TextStyle(
    fontFamily: studentFontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class StudentPalette extends ThemeExtension<StudentPalette> {
  const StudentPalette(this.brightness);
  final Brightness brightness;

  bool get dark => brightness == Brightness.dark;

  // Core surfaces
  Color get background =>
      dark ? const Color(0xff0b1120) : const Color(0xffedf6f8);
  Color get surface => dark ? const Color(0xff131e30) : Colors.white;
  Color get elevatedSurface =>
      dark ? const Color(0xff18263b) : const Color(0xffffffff);
  Color get secondarySurface =>
      dark ? const Color(0xff1b2d3e) : const Color(0xffd9f3f0);
  Color get field => dark ? const Color(0xff0f1a2a) : const Color(0xfff8fcfd);
  Color get active => dark ? const Color(0xff153f47) : const Color(0xffccefeb);

  // Typography
  Color get textPrimary =>
      dark ? const Color(0xfff1f5f9) : const Color(0xff102a43);
  Color get textSecondary =>
      dark ? const Color(0xff94a3b8) : const Color(0xff64748b);
  Color get textMuted =>
      dark ? const Color(0xff7f93aa) : const Color(0xff64748b);

  // Borders & controls
  Color get border => dark ? const Color(0xff243447) : const Color(0xffd4e5e8);
  Color get divider => dark ? const Color(0xff1f2f42) : const Color(0xffe6eff2);
  Color get button => dark ? const Color(0xff0d9488) : const Color(0xff0f766e);
  Color get primary => dark ? const Color(0xff5eead4) : const Color(0xff075985);
  Color get teal => dark ? studentSignature : const Color(0xff0d9488);
  Color get white => Colors.white;

  // Soft category tints
  Color get lightBlue =>
      dark ? const Color(0xff172c46) : const Color(0xffeff6ff);
  Color get lightTeal =>
      dark ? const Color(0xff11353b) : const Color(0xffecfdf5);
  Color get green => dark ? const Color(0xff12382b) : const Color(0xffecfdf5);
  Color get amber => dark ? const Color(0xff3d2e14) : const Color(0xfffffbeb);
  Color get lavender =>
      dark ? const Color(0xff282447) : const Color(0xffeef2ff);
  Color get rose => dark ? const Color(0xff3f1d28) : const Color(0xfffef2f2);
  Color get coral => dark ? const Color(0xff3c2419) : const Color(0xfffff7ed);

  // Semantic foregrounds
  Color get success => dark ? const Color(0xff34d399) : const Color(0xff059669);
  Color get warning => dark ? const Color(0xfffbbf24) : const Color(0xffd97706);
  Color get error => dark ? const Color(0xfff87171) : const Color(0xffdc2626);
  Color get info => dark ? const Color(0xff38bdf8) : const Color(0xff0284c7);

  // Category accents
  Color get blueAccent =>
      dark ? const Color(0xff60a5fa) : const Color(0xff2563eb);
  Color get indigoAccent =>
      dark ? const Color(0xff818cf8) : const Color(0xff4f46e5);
  Color get coralAccent =>
      dark ? const Color(0xfffb923c) : const Color(0xffea580c);

  LinearGradient get header => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xff0b1120), Color(0xff103d48), Color(0xff134e4a)]
        : const [Color(0xff075985), Color(0xff0d9488), studentSignature],
  );

  LinearGradient get actionGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xff0f3f4c), Color(0xff0d9488)]
        : const [Color(0xff075985), Color(0xff0f766e)],
  );

  LinearGradient get canvas => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: dark
        ? [background, background]
        : const [Color(0xffedf6f8), Color(0xfff3f9fb)],
  );

  List<BoxShadow> get cardShadow => dark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xff102a43).withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: const Color(0xff102a43).withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ];

  SystemUiOverlayStyle get systemOverlayStyle => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: surface,
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  );

  static StudentPalette of(BuildContext context) =>
      Theme.of(context).extension<StudentPalette>() ??
      StudentPalette(Theme.of(context).brightness);

  @override
  StudentPalette copyWith({Brightness? brightness}) =>
      StudentPalette(brightness ?? this.brightness);

  @override
  StudentPalette lerp(covariant StudentPalette? other, double t) =>
      other != null && t >= .5 ? other : this;
}

ThemeData studentTheme(Brightness brightness) {
  final palette = StudentPalette(brightness);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: studentSignature,
        brightness: brightness,
      ).copyWith(
        primary: palette.button,
        onPrimary: Colors.white,
        secondary: palette.teal,
        onSecondary: Colors.white,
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

  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(studentRadius),
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: palette.border),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: studentFontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    extensions: [palette],
    textTheme: TextTheme(
      displaySmall: StudentTypography.numericMetric.copyWith(
        color: palette.textPrimary,
      ),
      headlineMedium: StudentTypography.largePageTitle.copyWith(
        color: palette.textPrimary,
      ),
      headlineSmall: StudentTypography.studentName.copyWith(
        color: palette.textPrimary,
      ),
      titleLarge: StudentTypography.largePageTitle.copyWith(
        color: palette.textPrimary,
      ),
      titleMedium: StudentTypography.cardTitle.copyWith(
        color: palette.textPrimary,
      ),
      titleSmall: StudentTypography.sectionHeading.copyWith(
        color: palette.textPrimary,
        fontSize: 15,
      ),
      bodyLarge: StudentTypography.body.copyWith(
        color: palette.textPrimary,
        fontSize: 15,
      ),
      bodyMedium: StudentTypography.body.copyWith(
        color: palette.textPrimary,
      ),
      bodySmall: StudentTypography.secondaryInfo.copyWith(
        color: palette.textSecondary,
      ),
      labelLarge: StudentTypography.body.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: StudentTypography.secondaryInfo.copyWith(
        color: palette.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: StudentTypography.secondaryInfo.copyWith(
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
      titleTextStyle: StudentTypography.largePageTitle.copyWith(
        color: palette.textPrimary,
        fontSize: 22,
      ),
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: palette.dark ? 0 : 0.8,
      shadowColor: const Color(0xff102a43).withValues(alpha: .08),
      surfaceTintColor: Colors.transparent,
      shape: shape,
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
      labelStyle: StudentTypography.body.copyWith(color: palette.textSecondary),
      hintStyle: StudentTypography.body.copyWith(color: palette.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: palette.teal, width: 1.8),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: palette.error, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.button,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        textStyle: StudentTypography.cardTitle.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.button,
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
        minimumSize: const Size(44, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.primary,
        textStyle: StudentTypography.secondaryInfo.copyWith(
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
      labelStyle: StudentTypography.secondaryInfo.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.button;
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
      backgroundColor: palette.dark ? const Color(0xff1e293b) : palette.textPrimary,
      contentTextStyle: StudentTypography.body.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
