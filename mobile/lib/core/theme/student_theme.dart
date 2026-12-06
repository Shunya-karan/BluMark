import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const studentSignature = Color(0xff21c2bc);
const studentSpacing = 16.0;
const studentRadius = 16.0;
const _themeKey = 'student_appearance';
const _storage = FlutterSecureStorage();

Future<ThemeMode> loadStudentTheme() async {
  try {
    final value = await _storage.read(key: _themeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  } on Exception {
    return ThemeMode.system;
  }
}

final initialStudentTheme = Provider<ThemeMode>((ref) => ThemeMode.system);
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

class StudentPalette extends ThemeExtension<StudentPalette> {
  const StudentPalette(this.brightness);
  final Brightness brightness;
  bool get dark => brightness == Brightness.dark;
  Color get background =>
      dark ? const Color(0xff0b1120) : const Color(0xffe6f4f8);
  Color get surface => dark ? const Color(0xff162233) : const Color(0xfff0fcfa);
  Color get secondarySurface =>
      dark ? const Color(0xff203446) : const Color(0xffe7f8f5);
  Color get field => dark ? const Color(0xff101d2b) : const Color(0xfff7fffe);
  Color get active => dark ? const Color(0xff174349) : const Color(0xffc4f5ee);
  Color get textPrimary =>
      dark ? const Color(0xfff1f5f9) : const Color(0xff164e63);
  Color get textSecondary =>
      dark ? const Color(0xffc0d0d9) : const Color(0xff456878);
  Color get textMuted => textSecondary;
  Color get border => dark ? const Color(0xff263548) : const Color(0xffb6e5df);
  Color get button => dark ? const Color(0xff087b79) : const Color(0xff086c70);
  Color get primary => dark ? const Color(0xff7ee4df) : const Color(0xff075985);
  Color get teal => dark ? studentSignature : const Color(0xff087f83);
  Color get white => Colors.white;
  Color get lightBlue =>
      dark ? const Color(0xff1b3b56) : const Color(0xffdbeefa);
  Color get lightTeal =>
      dark ? const Color(0xff174349) : const Color(0xffd0f4ee);
  Color get green => dark ? const Color(0xff1a4134) : const Color(0xffd9f3e1);
  Color get amber => dark ? const Color(0xff4a3b25) : const Color(0xfffff0c9);
  Color get lavender =>
      dark ? const Color(0xff393451) : const Color(0xffece6fb);
  Color get rose => dark ? const Color(0xff493340) : const Color(0xfffce7ed);
  Color get success => dark ? const Color(0xff9ee6ae) : const Color(0xff166534);
  Color get warning => dark ? const Color(0xffffd581) : const Color(0xff854d0e);
  Color get error => dark ? const Color(0xffffb4bc) : const Color(0xff9f1239);

  LinearGradient get header => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xff0b1120), Color(0xff103d48), Color(0xff134e4a)]
        : const [Color(0xff075985), Color(0xff0d9488), studentSignature],
  );
  LinearGradient get canvas => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? [background, background]
        : const [Color(0xffe1f5f4), Color(0xffe6f4f8), Color(0xffedf5ff)],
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
        primary: palette.primary,
        onPrimary: palette.dark ? palette.background : Colors.white,
        secondary: palette.teal,
        secondaryContainer: palette.active,
        onSecondaryContainer: palette.textPrimary,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        onSurfaceVariant: palette.textSecondary,
        outline: palette.border,
        outlineVariant: palette.border,
        error: palette.error,
      );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(studentRadius),
  );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: palette.border),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.textPrimary,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: 0,
      shape: shape.copyWith(side: BorderSide(color: palette.border)),
      margin: const EdgeInsets.only(bottom: 8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.field,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: BorderSide(color: palette.teal, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.button,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: shape,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        elevation: 0,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.secondarySurface,
      indicatorColor: palette.active,
      elevation: 0,
      height: 70,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      shape: shape,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}
