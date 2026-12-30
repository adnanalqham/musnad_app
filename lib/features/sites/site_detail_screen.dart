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
import '../../presentation/widgets/offline_yemen_atlas.dart';
import '../../presentation/widgets/section_header.dart';
import '../civilizations/civilization_detail_screen.dart';
import '../journal/article_detail_screen.dart';
import '../musnad/inscription_detail_screen.dart';

/// Streamlined Site Detail: photo, title, short summary, essential reading,
/// and progressive disclosure for extra details & references.
class SiteDetailScreen extends StatelessWidget {
  const SiteDetailScreen({super.key, required this.siteId});
  final int siteId;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final repo = context.read<HeritageRepository>();

    return FutureBuilder<SiteDetail?>(
      future: repo.getSiteById(siteId),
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
              title: isEn ? 'Site not found' : 'الموقع غير موجود',
            ),
          );
        }

        final site = detail.site;
        final tr = site.translation(locale);
        final visibleArticles = detail.articles
            .where((a) => a.hasPublishedTranslation(locale))
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: Text(
              tr?.name ?? site.slug,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              FavoriteBookmarkBar(
                entityType: AppConstants.entitySite,
                entityId: site.id,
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
                media: site.heroMedia,
                locale: locale,
                aspectRatio: 4 / 3,
                enableLightbox: true,
                borderRadius: MusnadRadius.lg,
              ),
              const SizedBox(height: 16),
              Text(
                '${site.siteTypeLabel(locale)} · ${site.localizedGovernorate(locale)}',
                style: MusnadTypography.caption(
                  locale,
                  size: 12.2,
                  color: p.accent,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr?.name ?? site.slug,
                style: MusnadTypography.display(locale, size: 25, color: p.text),
              ),
              if (tr?.excerpt != null && tr!.excerpt!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  tr.excerpt!,
                  style: MusnadTypography.body(
                    locale,
                    size: 14.8,
                    color: p.textSecondary,
                    height: 1.58,
                  ),
                ),
              ],
              if (site.civilizations.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: site.civilizations
                      .map((c) => ActionChip(
                            label: Text(c.localizedName(locale)),
                            onPressed: () => Navigator.of(context).push(
                              musnadPageRoute(
                                CivilizationDetailScreen(civilizationId: c.id),
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 20),

              if (tr?.descriptionHtml != null) ...[
                EditorialHtmlView(html: tr!.descriptionHtml, locale: locale),
                const SizedBox(height: 18),
              ],
              if (tr?.significanceHtml != null) ...[
                Text(
                  isEn ? 'Why It Matters' : 'الأهمية التاريخية',
                  style: MusnadTypography.heading(locale, size: 17.5, color: p.text),
                ),
                const SizedBox(height: 6),
                EditorialHtmlView(html: tr!.significanceHtml, locale: locale),
                const SizedBox(height: 18),
              ],

              // More photos (if available)
              if (detail.gallery.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 150,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: detail.gallery.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, idx) => SizedBox(
                      width: 200,
                      child: MediaPlate(
                        media: detail.gallery[idx].media,
                        locale: locale,
                        aspectRatio: 4 / 3,
                        useThumbnail: true,
                        enableLightbox: true,
                        borderRadius: MusnadRadius.md,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Progressive disclosure for secondary details (location map, features, etc.)
              if (site.localizedPeriod(locale) != null ||
                  (site.hasCoordinates && !site.isOutsideYemen) ||
                  tr?.featuresHtml != null)
                Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: p.hairline)),
                  ),
                  child: ExpansionTile(
                    title: Text(
                      isEn ? 'More Details & Map' : 'تفاصيل إضافية والموقع',
                      style: MusnadTypography.heading(locale, size: 15, color: p.text),
                    ),
                    children: [
                      if (site.localizedPeriod(locale) != null)
                        MusnadSpecRow(
                          label: isEn ? 'Period' : 'الفترة',
                          value: site.localizedPeriod(locale)!,
                          locale: locale,
                          showDivider: false,
                        ),
                      if (tr?.featuresHtml != null) ...[
                        const SizedBox(height: 8),
                        EditorialHtmlView(html: tr!.featuresHtml, locale: locale),
                      ],
                      if (site.hasCoordinates && !site.isOutsideYemen) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(MusnadRadius.md),
                          child: OfflineYemenAtlas(
                            sites: [site],
                            focusSite: site,
                            locale: locale,
                            height: 190,
                            interactive: false,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

              if (detail.inscriptions.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  isEn ? 'Related Inscriptions' : 'نقوش مرتبطة',
                  style: MusnadTypography.heading(locale, size: 16.5, color: p.text),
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

              if (visibleArticles.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  isEn ? 'Related Reads' : 'مقالات مرتبطة',
                  style: MusnadTypography.heading(locale, size: 16.5, color: p.text),
                ),
                const SizedBox(height: 2),
                ...visibleArticles.asMap().entries.map((entry) {
                  final art = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    title: art.publishedTranslation(locale)!.title,
                    showDivider: entry.key < visibleArticles.length - 1,
                    onTap: () => Navigator.of(context).push(
                      musnadPageRoute(ArticleDetailScreen(articleId: art.id)),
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
