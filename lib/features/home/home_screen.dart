import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/entities/historical_site.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../civilizations/civilization_detail_screen.dart';
import '../journal/article_detail_screen.dart';
import '../journal/journal_screen.dart';
import '../library/library_screen.dart';
import '../musnad/musnad_screen.dart';
import '../sites/site_detail_screen.dart';
import '../sites/sites_screen.dart';

/// Serene, consumer-friendly Home feed (4 airy sections instead of 9).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onJumpTab});
  final ValueChanged<int> onJumpTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _loadedLocale;
  Future<_HomeFeed>? _future;

  Future<_HomeFeed> _load(String locale) async {
    final heritage = context.read<HeritageRepository>();
    final journal = context.read<JournalRepository>();

    final results = await Future.wait([
      heritage.getCivilizations(locale: locale),
      heritage.getSites(locale: locale),
      journal.getArticles(locale: locale),
    ]);

    final civs = results[0] as List<Civilization>;
    final sites = results[1] as List<HistoricalSite>;
    final articles = results[2] as List<Article>;

    final heroSite =
        sites.where((s) => s.slug == 'barran-temple-marib').firstOrNull ??
            (sites.isNotEmpty ? sites.first : null);
    final heroMediaId = heroSite?.heroMedia?.id;
    final distinctArticles = articles
        .where((a) => heroMediaId == null || a.heroMedia?.id != heroMediaId)
        .toList();
    final featuredArticle =
        distinctArticles.where((a) => a.isFeatured).firstOrNull ??
            (distinctArticles.isNotEmpty
                ? distinctArticles.first
                : (articles.isNotEmpty ? articles.first : null));
    final moreArticles = articles
        .where((a) => featuredArticle == null || a.id != featuredArticle.id)
        .take(2)
        .toList();

    return _HomeFeed(
      heroSite: heroSite,
      civilizations: civs.take(6).toList(),
      leadArticle: featuredArticle,
      moreArticles: moreArticles,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    if (_loadedLocale != locale || _future == null) {
      _loadedLocale = locale;
      _future = _load(locale);
    }

    return FutureBuilder<_HomeFeed>(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) {
          return Center(
            child: CircularProgressIndicator(color: p.accent),
          );
        }
        final data = snap.data!;

        return RefreshIndicator(
          color: p.accent,
          onRefresh: () async {
            setState(() => _future = _load(locale));
            await _future;
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: MusnadSpace.xl),
            children: [
              // 1. Clean featured hero image with subtle bottom scrim
              if (data.heroSite != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    MusnadSpace.screenX,
                    MusnadSpace.xs,
                    MusnadSpace.screenX,
                    28,
                  ),
                  child: _HeroSpotlightCard(
                    site: data.heroSite!,
                    locale: locale,
                    onTap: () => Navigator.of(context).push(
                      musnadPageRoute(SiteDetailScreen(siteId: data.heroSite!.id)),
                    ),
                  ),
                ),

              // 2. Clean Kingdoms horizontal strip
              if (data.civilizations.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: MusnadSpace.screenX),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEn ? 'Ancient Kingdoms' : 'الحضارات اليمنية',
                          style: MusnadTypography.heading(locale, size: 18, color: p.text),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onJumpTab(1),
                        style: TextButton.styleFrom(
                          foregroundColor: p.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: Text(
                          isEn ? 'See all' : 'الكل',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 188,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: MusnadSpace.screenX),
                    scrollDirection: Axis.horizontal,
                    itemCount: data.civilizations.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (_, idx) {
                      final civ = data.civilizations[idx];
                      return SizedBox(
                        width: 162,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(MusnadRadius.md),
                          onTap: () => Navigator.of(context).push(
                            musnadPageRoute(
                              CivilizationDetailScreen(civilizationId: civ.id),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MediaPlate(
                                media: civ.heroMedia,
                                locale: locale,
                                aspectRatio: 4 / 3,
                                useThumbnail: true,
                                borderRadius: MusnadRadius.md,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                civ.localizedName(locale),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MusnadTypography.heading(
                                  locale,
                                  size: 14.5,
                                  color: p.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                civ.localizedPeriod(locale),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MusnadTypography.caption(
                                  locale,
                                  size: 11.6,
                                  color: p.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 26),
              ],

              // 3. Curated latest reads (1 lead story + up to 2 quiet rows)
              if (data.leadArticle != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: MusnadSpace.screenX),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isEn ? 'Selected Reads' : 'مختارات القراءة',
                              style: MusnadTypography.heading(
                                locale,
                                size: 18,
                                color: p.text,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              musnadPageRoute(const JournalScreen()),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: p.accent,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            child: Text(
                              isEn ? 'All' : 'الكل',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Builder(builder: (_) {
                        final lead = data.leadArticle!;
                        final tr = lead.publishedTranslation(locale);
                        if (tr == null) return const SizedBox.shrink();
                        return InkWell(
                          borderRadius: BorderRadius.circular(MusnadRadius.lg),
                          onTap: () => Navigator.of(context).push(
                            musnadPageRoute(ArticleDetailScreen(articleId: lead.id)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              MediaPlate(
                                media: lead.heroMedia,
                                locale: locale,
                                aspectRatio: 16 / 9,
                                borderRadius: MusnadRadius.lg,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                tr.title,
                                style: MusnadTypography.heading(
                                  locale,
                                  size: 16.8,
                                  color: p.text,
                                  height: 1.32,
                                ),
                              ),
                              if (tr.excerpt != null && tr.excerpt!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  tr.excerpt!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: MusnadTypography.body(
                                    locale,
                                    size: 13.6,
                                    color: p.textSecondary,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                      if (data.moreArticles.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        ...data.moreArticles.asMap().entries.map((entry) {
                          final art = entry.value;
                          final tr = art.publishedTranslation(locale);
                          if (tr == null) return const SizedBox.shrink();
                          return MusnadListRow(
                            locale: locale,
                            title: tr.title,
                            subtitle: '${art.readingMinutes} ${isEn ? 'min read' : 'دقائق قراءة'}',
                            showDivider: entry.key < data.moreArticles.length - 1,
                            leading: SizedBox(
                              width: 72,
                              child: MediaPlate(
                                media: art.heroMedia,
                                locale: locale,
                                aspectRatio: 4 / 3,
                                useThumbnail: true,
                                borderRadius: MusnadRadius.sm,
                              ),
                            ),
                            onTap: () => Navigator.of(context).push(
                              musnadPageRoute(ArticleDetailScreen(articleId: art.id)),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 26),
                    ],
                  ),
                ),

              // 4. Clean 3-row gateway to Script, Library, and Atlas (keeps every feature reachable!)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: MusnadSpace.screenX),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEn ? 'Discover More' : 'اكتشف أيضاً',
                      style: MusnadTypography.heading(locale, size: 18, color: p.text),
                    ),
                    const SizedBox(height: 4),
                    MusnadListRow(
                      locale: locale,
                      leading: Icon(Icons.history_edu_outlined, color: p.accent, size: 22),
                      title: isEn ? 'Musnad Script & Inscriptions' : 'الخط المسند والنقوش',
                      subtitle: isEn
                          ? 'Alphabet keyboard and inscribed stones'
                          : 'الحروف المسندية وأمثلة النقوش',
                      onTap: () => Navigator.of(context).push(
                        musnadPageRoute(const MusnadScreen(embedded: false)),
                      ),
                    ),
                    MusnadListRow(
                      locale: locale,
                      leading: Icon(Icons.menu_book_outlined, color: p.accent, size: 22),
                      title: isEn ? 'Library & References' : 'المكتبة والكتب',
                      subtitle: isEn
                          ? 'Curated books on South Arabia'
                          : 'مختارات من الكتب والمراجع التاريخية',
                      onTap: () => Navigator.of(context).push(
                        musnadPageRoute(const LibraryScreen(embedded: false)),
                      ),
                    ),
                    MusnadListRow(
                      locale: locale,
                      leading: Icon(Icons.map_outlined, color: p.accent, size: 22),
                      title: isEn ? 'Sites Map' : 'خريطة المواقع الأثرية',
                      subtitle: isEn
                          ? 'Explore ancient sites across Yemen'
                          : 'تصفح المواقع التاريخية جغرافياً',
                      showDivider: false,
                      onTap: () => Navigator.of(context).push(
                        musnadPageRoute(const SitesScreen(initialAtlasMode: true)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroSpotlightCard extends StatelessWidget {
  const _HeroSpotlightCard({
    required this.site,
    required this.locale,
    required this.onTap,
  });

  final HistoricalSite site;
  final String locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tr = site.translation(locale);
    final media = site.heroMedia;

    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 4 / 3.4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(MusnadRadius.xl),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (media != null)
                Image.asset(
                  media.assetPath,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                )
              else
                Container(color: MusnadColors.obsidian),
              // Subtle atmospheric bottom scrim for effortless reading
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.35, 1.0],
                    colors: [
                      Colors.transparent,
                      Color(0xD9151813),
                    ],
                  ),
                ),
              ),
              PositionedDirectional(
                start: 18,
                end: 18,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      site.localizedGovernorate(locale),
                      style: MusnadTypography.caption(
                        locale,
                        size: 12,
                        color: MusnadColors.antiqueGoldSoft,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tr?.name ?? site.slug,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: MusnadTypography.display(
                        locale,
                        size: 24,
                        color: MusnadColors.surface,
                        height: 1.2,
                      ),
                    ),
                    if (tr?.excerpt != null && tr!.excerpt!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        tr.excerpt!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MusnadTypography.body(
                          locale,
                          size: 13.2,
                          color: MusnadColors.textOnDarkBody,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeFeed {
  const _HomeFeed({
    required this.heroSite,
    required this.civilizations,
    required this.leadArticle,
    required this.moreArticles,
  });

  final HistoricalSite? heroSite;
  final List<Civilization> civilizations;
  final Article? leadArticle;
  final List<Article> moreArticles;
}
