import 'package:flutter/material.dart';
import 'musnad_colors.dart';

/// Typography families & helpers bundled offline inside assets/fonts/.
abstract final class MusnadTypography {
  static const String arabicFamily = 'IBMPlexSansArabic';
  static const String englishFamily = 'Inter';
  static const String englishSerifFamily = 'Newsreader';
  static const String musnadFamily = 'NotoSansOldSouthArabian';

  static String uiFamily(String locale) =>
      locale == 'en' ? englishFamily : arabicFamily;

  static TextStyle display(
    String locale, {
    double size = 30,
    Color color = MusnadColors.charcoal,
    double height = 1.2,
    FontWeight? weight,
  }) {
    if (locale == 'en') {
      return TextStyle(
        fontFamily: englishSerifFamily,
        fontSize: size,
        fontWeight: weight ?? FontWeight.w500,
        letterSpacing: -0.35,
        height: height,
        color: color,
      );
    }
    return TextStyle(
      fontFamily: arabicFamily,
      fontSize: size,
      fontWeight: weight ?? FontWeight.w700,
      height: height + 0.08,
      color: color,
    );
  }

  static TextStyle heading(
    String locale, {
    double size = 20,
    Color color = MusnadColors.charcoal,
    FontWeight weight = FontWeight.w700,
    double height = 1.32,
  }) {
    return TextStyle(
      fontFamily: uiFamily(locale),
      fontSize: size,
      fontWeight: weight,
      height: locale == 'ar' ? height + 0.06 : height,
      color: color,
    );
  }

  static TextStyle body(
    String locale, {
    double size = 15,
    Color color = MusnadColors.charcoal,
    FontWeight weight = FontWeight.w400,
    double? height,
  }) {
    return TextStyle(
      fontFamily: uiFamily(locale),
      fontSize: size,
      fontWeight: weight,
      height: height ?? (locale == 'ar' ? 1.8 : 1.65),
      color: color,
    );
  }

  static TextStyle musnad({
    double size = 24,
    Color color = MusnadColors.antiqueGold,
    double height = 1.35,
    double letterSpacing = 1.0,
  }) {
    return TextStyle(
      fontFamily: musnadFamily,
      fontSize: size,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle caption(
    String locale, {
    double size = 12.5,
    Color color = MusnadColors.textMuted,
    FontWeight weight = FontWeight.w400,
  }) {
    return TextStyle(
      fontFamily: uiFamily(locale),
      fontSize: size,
      fontWeight: weight,
      height: 1.45,
      color: color,
    );
  }
}
