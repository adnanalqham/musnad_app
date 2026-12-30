import 'package:flutter/material.dart';

/// Unified mobile-native spacing, radius, and motion tokens for MUSNAD.
/// Derived from our museum-editorial design system and applied across every screen.
abstract final class MusnadSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double screenX = 20;
  static const double lg = 24;
  static const double xl = 32;
  static const double sectionGap = 28;
  static const double minTouch = 48;
}

abstract final class MusnadRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 22;
  static const double pill = 999;

  /// Nested radius helper so inner elements belong visually to their parent.
  static double nested(double outer, double inset) =>
      (outer - inset).clamp(6.0, outer);
}

abstract final class MusnadMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 260);
  static const Curve easeOutMuseum = Cubic(0.22, 1, 0.36, 1);
}
