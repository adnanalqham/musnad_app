import 'package:flutter/material.dart';
import 'musnad_colors.dart';
import 'musnad_design.dart';
import 'musnad_typography.dart';

abstract final class MusnadTheme {
  static ThemeData build(String locale, {bool isDark = false}) {
    final p = isDark ? MusnadPalette.dark : MusnadPalette.light;
    final fontFamily = MusnadTypography.uiFamily(locale);
    final isAr = locale == 'ar';

    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: MusnadColors.sabaeanRed,
            onPrimary: MusnadColors.ivory,
            secondary: MusnadColors.antiqueGold,
            onSecondary: MusnadColors.obsidian,
            tertiary: p.olive,
            surface: p.surface,
            onSurface: p.text,
            error: const Color(0xFFDB6B61),
            onError: MusnadColors.obsidian,
            outline: p.hairline,
            outlineVariant: p.hairline,
          )
        : const ColorScheme.light(
            primary: MusnadColors.sabaeanRed,
            onPrimary: MusnadColors.ivory,
            secondary: MusnadColors.antiqueGold,
            onSecondary: MusnadColors.obsidian,
            tertiary: MusnadColors.olive,
            surface: MusnadColors.surface,
            onSurface: MusnadColors.charcoal,
            error: MusnadColors.danger,
            onError: MusnadColors.surface,
            outline: MusnadColors.border,
            outlineVariant: MusnadColors.borderHairline,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.hairline,
      dividerTheme: DividerThemeData(
        color: p.hairline,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: MusnadSpace.screenX,
        toolbarHeight: 56,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: p.text,
        ),
        iconTheme: IconThemeData(color: p.text, size: 22),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.lg),
          side: BorderSide(color: p.hairline),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.surface,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(MusnadRadius.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.xl),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: MusnadColors.sabaeanRed,
          foregroundColor: MusnadColors.ivory,
          minimumSize: const Size(MusnadSpace.minTouch, MusnadSpace.minTouch),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MusnadRadius.md),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(MusnadSpace.minTouch, MusnadSpace.minTouch),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: isDark ? p.hairline : MusnadColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MusnadRadius.md),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.md),
          borderSide: BorderSide(color: p.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.md),
          borderSide: BorderSide(color: p.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.md),
          borderSide: BorderSide(color: p.accent, width: 1.4),
        ),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          color: p.textMuted,
          fontSize: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceSoft,
        selectedColor: isDark ? MusnadColors.ivory : MusnadColors.charcoal,
        disabledColor: p.plinth,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: p.text,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isDark ? MusnadColors.obsidian : MusnadColors.ivory,
        ),
        side: BorderSide(color: p.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.pill),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        showCheckmark: false,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.text,
        unselectedLabelColor: p.textMuted,
        indicatorColor: p.accent,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: p.hairline,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        iconColor: p.accent,
        collapsedIconColor: p.textMuted,
        shape: const Border(),
        collapsedShape: const Border(),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: MusnadColors.obsidian,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: MusnadColors.ivory,
          fontSize: 14,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.md),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: p.navBar,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.accent.withValues(alpha: isDark ? 0.22 : 0.11),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MusnadRadius.pill),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: p.accent, size: 22);
          }
          return IconThemeData(color: p.textMuted, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 11.2,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? p.accent : p.textMuted,
          );
        }),
      ),
      textTheme: TextTheme(
        displayLarge: MusnadTypography.display(locale, size: isAr ? 30 : 34, color: p.text),
        headlineMedium: MusnadTypography.display(locale, size: isAr ? 23 : 25, color: p.text),
        titleLarge: MusnadTypography.heading(locale, size: 19, color: p.text),
        titleMedium: MusnadTypography.heading(locale, size: 16, color: p.text),
        bodyLarge: MusnadTypography.body(locale, size: 15.5, color: p.text),
        bodyMedium: MusnadTypography.body(locale, size: 14.2, color: p.text),
        bodySmall: MusnadTypography.caption(locale, size: 12.2, color: p.textMuted),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
