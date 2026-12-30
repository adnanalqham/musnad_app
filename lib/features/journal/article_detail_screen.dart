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
import '../civilizations/civilization_detail_screen.dart';
import '../sites/site_detail_screen.dart';

/// Clean magazine-style article reading view with collapsible references.
class ArticleDetailScreen extends StatelessWidget {
  const ArticleDetailScreen({super.key, required this.articleId});
  final int articleId;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final repo = context.read<JournalRepository>();

    return FutureBuilder<ArticleDetail?>(
      future: repo.getArticleById(articleId, locale: locale),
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
              title: isEn ? 'Article not found' : 'المقال غير موجود',
            ),
          );
        }

        final article = detail.article;
        final pubTr = article.publishedTranslation(locale);
        final tr = pubTr ?? article.publishedTranslation('ar');

        if (tr == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyStateView(
              locale: locale,
              icon: Icons.article_outlined,
              title: isEn ? 'Unavailable right now' : 'هذا المقال غير متاح حالياً',
            ),
          );
        }

        final fallbackAr = pubTr == null && isEn;

        return Scaffold(
          appBar: AppBar(
            actions: [
              FavoriteBookmarkBar(
                entityType: AppConstants.entityArticle,
                entityId: article.id,
                locale: locale,
                compact: true,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              0,
              MusnadSpace.screenX,
              MusnadSpace.xl,
            ),
            children: [
              if (fallbackAr) ...[
                MusnadInlineNotice(
                  locale: 'en',
                  text: 'Available in Arabic below.',
                ),
                const SizedBox(height: 14),
              ],
              Directionality(
                textDirection: fallbackAr ? TextDirection.rtl : Directionality.of(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${article.readingMinutes} ${isEn ? 'min read' : 'دقائق قراءة'}',
                      style: MusnadTypography.caption(
                        locale,
                        size: 12,
                        color: p.accent,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr.title,
                      style: MusnadTypography.display(
                        fallbackAr ? 'ar' : locale,
                        size: 25,
                        color: p.text,
                      ),
                    ),
                    if (article.author != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        article.author!.localizedName(locale),
                        style: MusnadTypography.caption(
                          locale,
                          size: 12.6,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              MediaPlate(
                media: article.heroMedia,
                locale: locale,
                aspectRatio: 16 / 10,
                enableLightbox: true,
                borderRadius: MusnadRadius.lg,
              ),
              const SizedBox(height: 22),
              Directionality(
                textDirection: fallbackAr ? TextDirection.rtl : Directionality.of(context),
                child: EditorialHtmlView(
                  html: tr.bodyHtml,
                  locale: fallbackAr ? 'ar' : locale,
                  fontSize: 15.8,
                ),
              ),
              if (article.civilization != null || article.site != null) ...[
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (article.civilization != null)
                      ActionChip(
                        label: Text(article.civilization!.localizedName(locale)),
                        onPressed: () => Navigator.of(context).push(
                          musnadPageRoute(
                            CivilizationDetailScreen(
                              civilizationId: article.civilization!.id,
                            ),
                          ),
                        ),
                      ),
                    if (article.site != null)
                      ActionChip(
                        label: Text(article.site!.localizedName(locale)),
                        onPressed: () => Navigator.of(context).push(
                          musnadPageRoute(
                            SiteDetailScreen(siteId: article.site!.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              CitationBlock(citations: detail.citations, locale: locale),
              if (detail.related.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  isEn ? 'More Reads' : 'مقالات أخرى',
                  style: MusnadTypography.heading(locale, size: 17, color: p.text),
                ),
                const SizedBox(height: 4),
                ...detail.related.asMap().entries.map((entry) {
                  final ra = entry.value;
                  final rtr = ra.publishedTranslation(locale);
                  if (rtr == null) return const SizedBox.shrink();
                  return MusnadListRow(
                    locale: locale,
                    title: rtr.title,
                    showDivider: entry.key < detail.related.length - 1,
                    leading: SizedBox(
                      width: 66,
                      child: MediaPlate(
                        media: ra.heroMedia,
                        locale: locale,
                        aspectRatio: 4 / 3,
                        useThumbnail: true,
                        borderRadius: MusnadRadius.sm,
                      ),
                    ),
                    onTap: () => Navigator.of(context).pushReplacement(
                      musnadPageRoute(ArticleDetailScreen(articleId: ra.id)),
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }
}
