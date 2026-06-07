import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Editorial palette for [MealCapturePage].
abstract final class MealCapturePalette {
  static const Color cream = Color(0xFFFBFBF9);
  static const Color offBlack = Color(0xFF111111);
  static const Color mutedGrey = Color(0xFF666666);
  static const Color white = Color(0xFFFFFFFF);
  static const Color selectedTint = Color(0xFFF4F4F0);
}

/// Typography system inspired by the iOS Vocabulary app.
abstract final class MealCaptureTypography {
  static TextStyle serifDisplay({
    double size = 32,
    Color color = MealCapturePalette.offBlack,
    FontWeight weight = FontWeight.w400,
    double height = 1.15,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
      letterSpacing: -0.4,
    );
  }

  static TextStyle serifHeadline({Color color = MealCapturePalette.offBlack}) {
    return serifDisplay(size: 36, color: color, height: 1.1);
  }

  static TextStyle statusSerif({Color color = MealCapturePalette.offBlack}) {
    return GoogleFonts.playfairDisplay(
      fontSize: 22,
      color: color,
      fontWeight: FontWeight.w400,
      height: 1.35,
      letterSpacing: -0.2,
    );
  }

  static TextStyle metricsMono({Color color = MealCapturePalette.mutedGrey}) {
    return GoogleFonts.jetBrainsMono(
      fontSize: 11,
      color: color,
      fontWeight: FontWeight.w300,
      letterSpacing: 1.6,
      height: 1.6,
    );
  }

  static TextStyle scanButtonLabel({Color color = MealCapturePalette.white}) {
    return GoogleFonts.inter(
      fontSize: 11,
      color: color,
      fontWeight: FontWeight.w500,
      letterSpacing: 4.2,
    );
  }

  static TextStyle errorBody({Color color = MealCapturePalette.offBlack}) {
    return GoogleFonts.playfairDisplay(
      fontSize: 20,
      color: color,
      fontWeight: FontWeight.w400,
      height: 1.45,
      letterSpacing: -0.1,
    );
  }

  static TextStyle dictionaryListTitle({
    Color color = MealCapturePalette.offBlack,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: 20,
      color: color,
      fontWeight: FontWeight.w500,
      height: 1.25,
      letterSpacing: -0.2,
    );
  }

  static TextStyle dictionaryMetrics({
    Color color = MealCapturePalette.mutedGrey,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: 12,
      color: color,
      fontWeight: FontWeight.w300,
      letterSpacing: 1.4,
      height: 1.55,
    );
  }

  static TextStyle searchPlaceholder({
    Color color = MealCapturePalette.mutedGrey,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: 26,
      color: color.withValues(alpha: 0.55),
      fontWeight: FontWeight.w400,
      height: 1.2,
      letterSpacing: -0.3,
    );
  }

  static TextStyle searchInput({
    Color color = MealCapturePalette.offBlack,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: 26,
      color: color,
      fontWeight: FontWeight.w400,
      height: 1.2,
      letterSpacing: -0.3,
    );
  }

  static TextStyle fieldHintLabel({
    Color color = MealCapturePalette.mutedGrey,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: 15,
      color: color.withValues(alpha: 0.65),
      fontWeight: FontWeight.w400,
      height: 1.3,
      letterSpacing: 0.1,
    );
  }

  static TextStyle fieldInput({
    Color color = MealCapturePalette.offBlack,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: 28,
      color: color,
      fontWeight: FontWeight.w400,
      height: 1.25,
      letterSpacing: -0.3,
    );
  }

  static TextStyle textLink({
    Color color = MealCapturePalette.offBlack,
  }) {
    return GoogleFonts.inter(
      fontSize: 10,
      color: color,
      fontWeight: FontWeight.w500,
      letterSpacing: 3.6,
    );
  }

  static TextStyle goalOptionTitle({
    Color color = MealCapturePalette.offBlack,
    FontWeight weight = FontWeight.w400,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: 24,
      color: color,
      fontWeight: weight,
      height: 1.25,
      letterSpacing: -0.25,
    );
  }

  static TextStyle detailMono({Color color = MealCapturePalette.offBlack}) {
    return GoogleFonts.jetBrainsMono(
      fontSize: 12,
      color: color,
      fontWeight: FontWeight.w200,
      letterSpacing: 1.8,
      height: 1.75,
    );
  }

  static TextStyle downloadProgressMetric({
    Color color = MealCapturePalette.offBlack,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: 11,
      color: color,
      fontWeight: FontWeight.w300,
      letterSpacing: 4.8,
      height: 1.6,
    );
  }

  static TextStyle navLabel({
    required bool active,
    Color? inactiveColor,
  }) {
    return GoogleFonts.inter(
      fontSize: 10,
      color: active
          ? MealCapturePalette.offBlack
          : (inactiveColor ?? MealCapturePalette.mutedGrey),
      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
      letterSpacing: 3.4,
    );
  }
}
