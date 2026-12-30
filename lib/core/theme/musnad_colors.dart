import 'package:flutter/material.dart';

/// Official MUSNAD brand & museum editorial color tokens (from DESIGN.md).
abstract final class MusnadColors {
  static const Color sabaeanRed = Color(0xFF8E3028);
  static const Color sabaeanRedDark = Color(0xFF74241E);
  static const Color logoCrimson = Color(0xFF7C1412);

  static const Color ivory = Color(0xFFF3EBDD);
  static const Color ivorySoft = Color(0xFFFAF6EF);
  static const Color surface = Color(0xFFFFFEFC);
  static const Color surfaceMuted = Color(0xFFEAE2D4);
  static const Color plinth = Color(0xFFE9E2D4);

  static const Color antiqueGold = Color(0xFFC5A46D);
  static const Color antiqueGoldSoft = Color(0xFFDEC89E);

  static const Color charcoal = Color(0xFF252923);
  static const Color charcoalSoft = Color(0xFF31362E);
  static const Color obsidian = Color(0xFF181B16);
  static const Color obsidianElevated = Color(0xFF21251E);

  static const Color olive = Color(0xFF68765A);
  static const Color textMuted = Color(0xFF6E6A62);
  static const Color textSecondary = Color(0xFF464941);
  static const Color textOnDarkMuted = Color(0xFFBFB6A7);
  static const Color textOnDarkBody = Color(0xFFD8D0C3);

  static const Color border = Color(0xFFDED5C6);
  static const Color borderHairline = Color(0x1F252923);
  static const Color borderDarkHairline = Color(0x24F3EBDD);

  static const Color danger = Color(0xFFA33A32);
  static const Color info = Color(0xFF49677A);

  /// Parse a CSS hex color stored in SQLite (e.g. '#8E3028') safely.
  static Color fromHex(String? hex, {Color fallback = sabaeanRed}) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final value = int.tryParse('FF$clean', radix: 16);
      if (value != null) return Color(value);
    } else if (clean.length == 8) {
      final value = int.tryParse(clean, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }

  /// Clothbound book jacket tones matching Laravel Book::jacketTone().
  static ({Color bg, Color rule, Color text, Color muted}) bookJacketTone(String? categorySlug) {
    return switch (categorySlug) {
      'books-musnad' => (
          bg: const Color(0xFF252923),
          rule: const Color(0xFFC5A46D),
          text: const Color(0xFFF3EBDD),
          muted: const Color(0xFFCFC5B2),
        ),
      'books-saba' => (
          bg: const Color(0xFF7C1F1A),
          rule: const Color(0xFFDFC495),
          text: const Color(0xFFF8F2E7),
          muted: const Color(0xFFE5D3B8),
        ),
      'books-ancient-yemen' => (
          bg: const Color(0xFF6E2B24),
          rule: const Color(0xFFDFC495),
          text: const Color(0xFFF7F1E6),
          muted: const Color(0xFFE2D0B7),
        ),
      'books-archaeology' => (
          bg: const Color(0xFF49543F),
          rule: const Color(0xFFDFC99D),
          text: const Color(0xFFF4EFE5),
          muted: const Color(0xFFD7D2C3),
        ),
      'books-other-kingdoms' => (
          bg: const Color(0xFF5C4528),
          rule: const Color(0xFFE4CB99),
          text: const Color(0xFFF5EFE4),
          muted: const Color(0xFFDCD1BD),
        ),
      'books-english' => (
          bg: const Color(0xFF334855),
          rule: const Color(0xFFDFC698),
          text: const Color(0xFFF3EFE7),
          muted: const Color(0xFFCED4D5),
        ),
      _ => (
          bg: const Color(0xFF74241E),
          rule: const Color(0xFFC5A46D),
          text: const Color(0xFFF3EBDD),
          muted: const Color(0xFFDFD3C0),
        ),
    };
  }
}

/// Adaptive light/dark palette built strictly from MUSNAD's official brand colors.
@immutable
class MusnadPalette {
  const MusnadPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceSoft,
    required this.plinth,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.hairline,
    required this.accent,
    required this.gold,
    required this.olive,
    required this.userBubble,
    required this.userBubbleText,
    required this.navBar,
  });

  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceSoft;
  final Color plinth;
  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color hairline;
  final Color accent;
  final Color gold;
  final Color olive;
  final Color userBubble;
  final Color userBubbleText;
  final Color navBar;

  static const light = MusnadPalette(
    isDark: false,
    background: MusnadColors.ivory,
    surface: MusnadColors.surface,
    surfaceSoft: MusnadColors.ivorySoft,
    plinth: MusnadColors.plinth,
    text: MusnadColors.charcoal,
    textSecondary: MusnadColors.textSecondary,
    textMuted: MusnadColors.textMuted,
    hairline: MusnadColors.borderHairline,
    accent: MusnadColors.sabaeanRed,
    gold: MusnadColors.antiqueGold,
    olive: MusnadColors.olive,
    userBubble: MusnadColors.charcoal,
    userBubbleText: MusnadColors.ivory,
    navBar: MusnadColors.ivorySoft,
  );

  static const dark = MusnadPalette(
    isDark: true,
    background: Color(0xFF141712),
    surface: Color(0xFF1E221B),
    surfaceSoft: Color(0xFF252922),
    plinth: Color(0xFF1A1D17),
    text: Color(0xFFF3EBDD),
    textSecondary: Color(0xFFD0C7B7),
    textMuted: Color(0xFF9F9789),
    hairline: Color(0x22F3EBDD),
    accent: Color(0xFFC85D53),
    gold: MusnadColors.antiqueGold,
    olive: Color(0xFF93A582),
    userBubble: Color(0xFF2B3027),
    userBubbleText: Color(0xFFF3EBDD),
    navBar: Color(0xFF181B16),
  );
}

extension MusnadPaletteX on BuildContext {
  MusnadPalette get musnad =>
      Theme.of(this).brightness == Brightness.dark
          ? MusnadPalette.dark
          : MusnadPalette.light;
}
