import 'package:flutter/material.dart';

/// Colours from the MVP 3 Figma screens. Screens use these names, never
/// colour codes (plan 3.1).
abstract final class AppColors {
  static const navy = Color(0xFF0C1739);
  static const lime = Color(0xFFC9D522);
  static const orange = Color(0xFFFF5117);
  static const sky = Color(0xFFBEE6FF);
  static const card = Color(0xFFF7F7F7);
  static const placeholder = Color(0xFFD9D9D9);
  static const white = Colors.white;

  /// Lime text on white is hard to read (plan 3.2), so secondary text is
  /// navy at reduced strength instead.
  static const muted = Color(0xFF5A6278);

  /// Edge of the phone outline around the app on desktop.
  static const phoneEdge = Color(0xFF2A3557);

  /// Error messages on white: dark red, for contrast (orange is too light).
  static const errorText = Color(0xFFB3261E);

  /// Soft orange: the search box border and the scanner hint bubble.
  static const orangeSoft = Color(0xFFFFA587);
  static const orangeMist = Color(0xE6FFE9E3);

  /// Navy see-through: shadows and buttons over the camera.
  static const navyShadow = Color(0x220C1739);
  static const navyTint = Color(0x330C1739);
  static const navyGlass = Color(0x990C1739);

  /// The light highlight behind the current tab in the navigation bar.
  static const highlight = Color(0x55FFFFFF);
  static const camera = Colors.black;
}

/// Chewy for headings, Poppins for everything else. Both are bundled in
/// assets/fonts with their licences (Apache 2.0 and SIL OFL 1.1).
abstract final class AppText {
  static const heading = 'Chewy';
  static const body = 'Poppins';

  static const title = TextStyle(
      fontFamily: heading, fontSize: 32, color: AppColors.navy, height: 1.1);
  static const section = TextStyle(
      fontFamily: heading, fontSize: 24, color: AppColors.navy, height: 1.15);
  static const label =
      TextStyle(fontFamily: body, fontSize: 14, color: AppColors.navy);
  static const small =
      TextStyle(fontFamily: body, fontSize: 12, color: AppColors.muted);
  static const strong = TextStyle(
      fontFamily: body,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.navy);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.navy,
    onPrimary: AppColors.white,
    secondary: AppColors.lime,
    onSecondary: AppColors.navy,
    tertiary: AppColors.orange,
    onTertiary: AppColors.white,
    error: AppColors.orange,
    onError: AppColors.white,
    surface: AppColors.white,
    onSurface: AppColors.navy,
  );
  final base = ThemeData(
      colorScheme: scheme, useMaterial3: true, fontFamily: AppText.body);
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const buttonText = TextStyle(
      fontFamily: AppText.body, fontSize: 16, fontWeight: FontWeight.w700);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.white,
    textTheme: base.textTheme
        .apply(bodyColor: AppColors.navy, displayColor: AppColors.navy),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.navy,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppText.section,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.white,
        minimumSize: const Size(160, 48),
        shape: pill,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy,
        side: const BorderSide(color: AppColors.navy, width: 1.5),
        minimumSize: const Size(160, 48),
        shape: pill,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.navy),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.navy,
      contentTextStyle:
          TextStyle(fontFamily: AppText.body, color: AppColors.white),
      actionTextColor: AppColors.lime,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: AppText.section,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: AppColors.navy, width: 2)),
    ),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: AppColors.orange),
    dividerTheme:
        const DividerThemeData(color: AppColors.placeholder, thickness: 1),
  );
}
