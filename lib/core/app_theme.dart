import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

abstract final class AppColors {
  static const accent = Color(0xFFC2410C);
  static const brand = Color(0xFFFF6B00);
  static const ink = Color(0xFF17171A);
  static const ink2 = Color(0xFF6E6E73);
  static const ink3 = Color(0xFFA1A1A6);
  static const line = Color(0xFFEDEDF0);
  static const canvas = Color(0xFFFBFAF7);
  static const success = Color(0xFF339C59);
  static const danger = Color(0xFFC72B1F);
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.accent,
        secondary: AppColors.brand,
        surface: Colors.white,
        error: AppColors.danger,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.canvas,
    splashFactory: InkSparkle.splashFactory,
    fontFamilyFallback: const ['PingFang SC', 'Noto Sans CJK SC'],
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: true,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: AppColors.ink,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.line,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.accent),
        minimumSize: const Size(44, 44),
        shape: const StadiumBorder(),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: InputBorder.none,
      hintStyle: TextStyle(color: AppColors.ink3, fontSize: 14.5),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xDD17171A),
      contentTextStyle: TextStyle(color: Colors.white, fontSize: 13.5),
      behavior: SnackBarBehavior.floating,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: CupertinoPageTransitionsBuilder()},
    ),
  );
}

const appShadow = [
  BoxShadow(color: Color(0x12000000), blurRadius: 18, offset: Offset(0, 8)),
];
