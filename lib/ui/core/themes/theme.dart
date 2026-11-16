import 'package:flutter/material.dart';
import 'colors.gen.dart';
import 'fonts.gen.dart';

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        primary: ColorName.accent,
        surface: ColorName.white,
        surfaceContainerHighest: ColorName.gray100,
        onSurface: ColorName.black,
        outline: ColorName.gray300,
      ),
      scaffoldBackgroundColor: ColorName.gray50,
      appBarTheme: AppBarTheme(
        backgroundColor: ColorName.white,
        foregroundColor: ColorName.black,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: ColorName.black,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          fontFamily: FontFamily.pretendard,
        ),
      ),
      cardTheme: CardThemeData(
        color: ColorName.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: ColorName.gray300, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColorName.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ColorName.gray300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ColorName.gray300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ColorName.accent, width: 2),
        ),
      ),
      fontFamily: FontFamily.pretendard,
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: ColorName.accentEmphasis,
        surface: ColorName.dark1,
        surfaceContainerHighest: ColorName.dark2,
        onSurface: ColorName.dark8,
        outline: ColorName.dark3,
      ),
      scaffoldBackgroundColor: ColorName.dark0,
      appBarTheme: AppBarTheme(
        backgroundColor: ColorName.dark1,
        foregroundColor: ColorName.dark8,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: ColorName.dark8,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          fontFamily: FontFamily.pretendard,
        ),
      ),
      cardTheme: CardThemeData(
        color: ColorName.dark1,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: ColorName.dark3, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColorName.dark0,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ColorName.dark3),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ColorName.dark3),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ColorName.accentEmphasis, width: 2),
        ),
      ),
      fontFamily: FontFamily.pretendard,
    );
  }
}
