import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:flutter/material.dart';

/// Builds hand-authored Material 3 light or dark ThemeData with DuoLink extensions.
ThemeData buildDuoTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  const tokens = AppTokens.defaults;

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: c.accentPrimary,
    onPrimary: c.accentOnPrimary,
    secondary: c.accentPrimary,
    onSecondary: c.accentOnPrimary,
    error: c.statusDanger,
    onError: c.accentOnPrimary,
    surface: c.surfaceBase,
    onSurface: c.textPrimary,
    surfaceContainerLowest: c.surfaceSunken,
    surfaceContainerLow: c.surfaceBase,
    surfaceContainer: c.surfaceRaised,
    surfaceContainerHigh: c.surfaceRaised,
    surfaceContainerHighest: c.surfaceSunken,
    onSurfaceVariant: c.textSecondary,
    outline: c.hairline,
    outlineVariant: c.hairline,
  );

  // Inter scale: 12 / 14 / 16 / 18 / 22 / 28, weights 400 / 500 / 600
  TextTheme buildTextTheme() {
    const family = 'Inter';
    return TextTheme(
      headlineMedium: TextStyle(
        fontFamily: family,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: c.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: family,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: c.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: family,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: c.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: family,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: c.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: family,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: c.textPrimary,
      ),
      labelLarge: TextStyle(
        fontFamily: family,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: c.textPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: family,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.35,
        color: c.textSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: family,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: c.textSecondary,
      ),
    );
  }

  final textTheme = buildTextTheme();

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    colorScheme: colorScheme,
    scaffoldBackgroundColor: c.surfaceBase,
    textTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[c, tokens],
    appBarTheme: AppBarTheme(
      backgroundColor: c.surfaceRaised,
      foregroundColor: c.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: c.hairline)),
    ),
    dividerTheme: DividerThemeData(
      color: c.hairline,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceSunken,
      contentPadding: EdgeInsets.symmetric(
        horizontal: tokens.space16,
        vertical: tokens.space12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radius12),
        borderSide: BorderSide(color: c.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radius12),
        borderSide: BorderSide(color: c.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radius12),
        borderSide: BorderSide(color: c.accentPrimary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radius12),
        borderSide: BorderSide(color: c.statusDanger, width: 1.5),
      ),
    ),
    cardTheme: CardThemeData(
      color: c.surfaceRaised,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radius12),
        side: BorderSide(color: c.hairline),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.textPrimary,
      contentTextStyle: textTheme.bodyMedium?.copyWith(color: c.surfaceBase),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
