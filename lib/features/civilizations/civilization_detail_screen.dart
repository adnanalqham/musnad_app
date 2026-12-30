import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../presentation/widgets/citation_block.dart';
import '../../presentation/widgets/editorial_html_view.dart';
import '../../presentation/widgets/favorite_bookmark_bar.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import '../library/book_detail_screen.dart';
import '../musnad/inscription_detail_screen.dart';
import '../sites/site_detail_screen.dart';

/// Streamlined Civilization Detail — clean reading + progressive disclosure.
class CivilizationDetailScreen extends StatelessWidget {
  const CivilizationDetailScreen({super.key, required this.civilizationId});
  final int civilizationId;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final repo = context.read<HeritageRepository>();

    return FutureBuilder<CivilizationDetail?>(
      future: repo.getCivilizationById(civilizationId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: CircularProgressIndicator(color: p.accent)),
          );
        }
        final detail = snapshot.data;
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyStateView(
              locale: locale,
              icon: Icons.error_outline,
              title: isEn ? 'Record not found' : 'السجل غير موجود',
            ),
          );
        }

        final civ = detail.civilization;
        final tr = civ.translation(locale);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              tr?.name ?? civ.slug,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              FavoriteBookmarkBar(
                entityType: AppConstants.entityCivilization,
                entityId: civ.id,
                locale: locale,
                compact: true,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              MusnadSpace.xs,
              MusnadSpace.screenX,
              MusnadSpace.xl,
            ),
            children: [
              MediaPlate(
                media: civ.heroMedia,
                locale: locale,
                aspectRatio: 4 / 3,
                enableLightbox: true,
                borderRadius: MusnadRadius.lg,
              ),
              const SizedBox(height: 16),
              Text(
                [
                  civ.localizedPeriod(locale),
                  if (civ.localizedCapital(locale) != null)
                    civ.localizedCapital(locale)!,
                ].join(' · '),
                style: MusnadTypography.caption(
                  locale,
                  size: 12.2,
                  color: p.accent,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr?.name ?? civ.slug,
                style: MusnadTypography.display(locale, size: 26, color: p.text),
              ),
              if (tr?.summary != null && tr!.summary!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  tr.summary!,
                  style: MusnadTypography.body(
                    locale,
                    size: 14.8,
                    color: p.textSecondary,
                    height: 1.58,
                  ),
                ),
              ],
              const SizedBox(height: 20),

              if (tr?.overviewHtml != null) ...[
                EditorialHtmlView(html: tr!.overviewHtml, locale: locale),
                const SizedBox(height: 18),
              ],

              // Progressive disclosure for extended historical topics & timeline
              if (tr?.geographyHtml != null ||
                  tr?.languageScriptHtml != null ||
                  tr?.economyArchitectureHtml != null ||
                  (tr != null && tr.timeline.isNotEmpty))
                Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: p.hairline)),
                  ),
                  child: ExpansionTile(
                    title: Text(
                      isEn ? 'Read More History' : 'تفاصيل تاريخية إضافية',
                      style: MusnadTypography.heading(locale, size: 15, color: p.text),
                    ),
                    children: [
                      if (tr?.geographyHtml != null) ...[
                        EditorialHtmlView(html: tr!.geographyHtml, locale: locale),
                        const SizedBox(height: 14),
                      ],
                      if (tr?.languageScriptHtml != null) ...[
                        EditorialHtmlView(html: tr!.languageScriptHtml, locale: locale),
                        const SizedBox(height: 14),
                      ],
                      if (tr?.economyArchitectureHtml != null) ...[
                        EditorialHtmlView(html: tr!.economyArchitectureHtml, locale: locale),
                        const SizedBox(height: 14),
                      ],
                      if (tr != null && tr.timeline.isNotEmpty)
                        ...tr.timeline.map((item) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.period,
                                    style: MusnadTypography.caption(
                                      locale,
                                      size: 12,
                                      color: p.accent,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.event,
                                    style: MusnadTypography.body(locale, size: 13.8, color: p.text),
                                  ),
                                ],
                              ),
                            )),
                    ],
                  ),
                ),

              if (detail.sites.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  isEn ? 'Key Sites' : 'أبرز المواقع',
                  style: MusnadTypography.heading(locale, size: 17, color: p.text),
                ),
                const SizedBox(height: 4),
                ...detail.sites.asMap().entries.map((entry) {
                  final st = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    title: st.localizedName(locale),
                    subtitle: st.localizedGovernorate(locale),
                    showDivider: entry.key < detail.sites.length - 1,
                    leading: SizedBox(
                      width: 66,
                      child: MediaPlate(
                        media: st.heroMedia,
                        locale: locale,
                        aspectRatio: 4 / 3,
                        useThumbnail: true,
                        borderRadius: MusnadRadius.sm,
                      ),
                    ),
                    onTap: () => Navigator.of(context).push(
                      musnadPageRoute(SiteDetailScreen(siteId: st.id)),
                    ),
                  );
                }),
              ],

              if (detail.inscriptions.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  isEn ? 'Inscriptions' : 'نقوش مسندية',
                  style: MusnadTypography.heading(locale, size: 17, color: p.text),
                ),
                const SizedBox(height: 2),
                ...detail.inscriptions.asMap().entries.map((entry) {
                  final ins = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    title: ins.localizedTitle(locale),
                    showDivider: entry.key < detail.inscriptions.length - 1,
                    onTap: () => Navigator.of(context).push(
                      musnadPageRoute(
                        InscriptionDetailScreen(inscriptionId: ins.id),
                      ),
                    ),
                  );
                }),
              ],

              if (detail.books.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  isEn ? 'Books' : 'كتب مرتبطة',
                  style: MusnadTypography.heading(locale, size: 17, color: p.text),
                ),
                const SizedBox(height: 2),
                ...detail.books.asMap().entries.map((entry) {
                  final bk = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    title: bk.displayTitle(locale),
                    subtitle: bk.authorsLabel(locale),
                    showDivider: entry.key < detail.books.length - 1,
                    leading: Icon(Icons.menu_book_outlined, color: p.accent, size: 20),
                    onTap: () => Navigator.of(context).push(
                      musnadPageRoute(BookDetailScreen(bookId: bk.id)),
                    ),
                  );
                }),
              ],

              const SizedBox(height: 16),
              CitationBlock(citations: detail.citations, locale: locale),
            ],
          ),
        );
      },
    );
  }
}
