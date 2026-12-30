import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../localization/app_theme_controller.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import '../pages/static_page_screen.dart';

/// Clean consumer Account / Settings screen.
/// Zero database inventory stats, zero engine jargon, real Language & Theme toggles.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final localeCtrl = context.watch<AppLocaleController>();
    final themeCtrl = context.watch<AppThemeController>();
    final locale = localeCtrl.localeCode;
    final isEn = locale == 'en';
    final s = AppStrings(locale);

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(
        MusnadSpace.screenX,
        MusnadSpace.sm,
        MusnadSpace.screenX,
        MusnadSpace.xl,
      ),
      children: [
        // Calm minimal brand identity header (no dark dashboard box, no counts!)
        Row(
          children: [
            const BrandLogoMark(size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.appName,
                    style: MusnadTypography.display(locale, size: 22, color: p.text),
                  ),
                  Text(
                    isEn ? 'Guide to Ancient Yemen' : 'دليل اليمن القديم',
                    style: MusnadTypography.caption(
                      locale,
                      size: 13,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),

        // Preferences: Language & real Appearance (Light / Dark)
        Text(
          isEn ? 'Preferences' : 'التفضيلات',
          style: MusnadTypography.caption(
            locale,
            size: 12.2,
            color: p.textMuted,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),

        // Language row
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.hairline)),
          ),
          child: Row(
            children: [
              Icon(Icons.translate_rounded, size: 21, color: p.textSecondary),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  isEn ? 'Language' : 'اللغة',
                  style: MusnadTypography.heading(locale, size: 15, color: p.text),
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ar', label: Text('العربية')),
                  ButtonSegment(value: 'en', label: Text('EN')),
                ],
                selected: {locale},
                showSelectedIcon: false,
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected) ? p.text : p.surface),
                  foregroundColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected) ? p.background : p.text),
                  side: WidgetStatePropertyAll(BorderSide(color: p.hairline)),
                ),
                onSelectionChanged: (val) {
                  if (val.first != locale) localeCtrl.toggleLocale();
                },
              ),
            ],
          ),
        ),

        // Theme / Appearance row (REAL Light/Dark mode!)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.hairline)),
          ),
          child: Row(
            children: [
              Icon(
                themeCtrl.isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                size: 21,
                color: p.textSecondary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  isEn ? 'Appearance' : 'المظهر',
                  style: MusnadTypography.heading(locale, size: 15, color: p.text),
                ),
              ),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(isEn ? 'Light' : 'فاتح'),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(isEn ? 'Dark' : 'داكن'),
                  ),
                ],
                selected: {themeCtrl.isDark},
                showSelectedIcon: false,
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected) ? p.text : p.surface),
                  foregroundColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected) ? p.background : p.text),
                  side: WidgetStatePropertyAll(BorderSide(color: p.hairline)),
                ),
                onSelectionChanged: (val) => themeCtrl.setDark(val.first),
              ),
            ],
          ),
        ),

        const SizedBox(height: 28),
        Text(
          isEn ? 'About' : 'حول التطبيق',
          style: MusnadTypography.caption(
            locale,
            size: 12.2,
            color: p.textMuted,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        _AboutRow(title: s.pageAbout, slug: 'about', locale: locale),
        _AboutRow(title: s.pageMethodology, slug: 'methodology', locale: locale),
        _AboutRow(title: s.pageCredits, slug: 'credits', locale: locale),
        _AboutRow(title: s.pagePrivacy, slug: 'privacy', locale: locale),
        _AboutRow(
          title: s.pageTerms,
          slug: 'terms',
          locale: locale,
          showDivider: false,
        ),

        const SizedBox(height: 28),
        Center(
          child: Text(
            isEn ? 'MUSNAD · Version 1.0' : 'مُسند · الإصدار 1.0',
            style: MusnadTypography.caption(locale, size: 12, color: p.textMuted),
          ),
        ),
      ],
    );

    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEn ? 'Account & Settings' : 'حسابي'),
      ),
      body: body,
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.title,
    required this.slug,
    required this.locale,
    this.showDivider = true,
  });

  final String title;
  final String slug;
  final String locale;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    return MusnadListRow(
      locale: locale,
      leading: Icon(Icons.description_outlined, size: 20, color: p.textMuted),
      title: title,
      showDivider: showDivider,
      verticalPadding: 13,
      onTap: () => Navigator.of(context).push(
        musnadPageRoute(StaticPageScreen(slug: slug)),
      ),
    );
  }
}
