import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/entities/taxonomy_and_sources.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import 'article_detail_screen.dart';

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _categorySlug;
  String? _tagSlug;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final repo = context.read<JournalRepository>();

    final content = FutureBuilder<List<Object>>(
      future: Future.wait([
        repo.getArticles(
          locale: locale,
          query: _query,
          categorySlug: _categorySlug,
          tagSlug: _tagSlug,
        ),
        repo.getArticleCategories(),
        repo.getTags(),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
          );
        }
        final articles = snapshot.data![0] as List<Article>;
        final categories = snapshot.data![1] as List<Category>;
        final tags = snapshot.data![2] as List<TagItem>;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.sm,
            MusnadSpace.screenX,
            MusnadSpace.xl,
          ),
          children: [
            MusnadSearchField(
              controller: _searchCtrl,
              hintText: s.pick('ابحث في المقالات...', 'Search articles...'),
              onChanged: (v) => setState(() => _query = v),
              onClear: () {
                _searchCtrl.clear();
                setState(() => _query = '');
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    label: Text(s.all),
                    selected: _categorySlug == null,
                    onSelected: (_) => setState(() => _categorySlug = null),
                  ),
                  const SizedBox(width: 6),
                  ...categories.map((cat) => Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(cat.localizedName(locale)),
                          selected: _categorySlug == cat.slug,
                          onSelected: (_) => setState(
                            () => _categorySlug =
                                _categorySlug == cat.slug ? null : cat.slug,
                          ),
                        ),
                      )),
                ],
              ),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: tags.map((tg) => Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: FilterChip(
                          label: Text(
                            '#${tg.localizedName(locale)}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: _tagSlug == tg.slug,
                          onSelected: (_) => setState(
                            () => _tagSlug = _tagSlug == tg.slug ? null : tg.slug,
                          ),
                        ),
                      )).toList(),
                ),
              ),
            ],
            if (locale == 'en') ...[
              const SizedBox(height: 12),
              MusnadInlineNotice(
                locale: locale,
                text: 'Showing reviewed English editions only; drafts remain hidden until approved.',
              ),
            ],
            const SizedBox(height: 18),
            if (articles.isEmpty)
              EmptyStateView(
                locale: locale,
                icon: Icons.article_outlined,
                title: s.noResults,
                message: s.tryDifferentFilter,
              )
            else ...[
              // Lead essay displayed as an open full-width editorial feature
              Builder(builder: (_) {
                final lead = articles.first;
                final tr = lead.publishedTranslation(locale);
                if (tr == null) return const SizedBox.shrink();
                return Container(
                  padding: EdgeInsets.only(bottom: articles.length > 1 ? 20 : 0),
                  decoration: BoxDecoration(
                    border: articles.length > 1
                        ? const Border(
                            bottom: BorderSide(color: MusnadColors.borderHairline),
                          )
                        : null,
                  ),
                  child: InkWell(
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
                          aspectRatio: 16 / 10,
                          borderRadius: MusnadRadius.lg,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${lead.category?.localizedName(locale) ?? ''} · ${lead.readingMinutes} ${s.pick('دقائق قراءة', 'min read')}',
                          style: MusnadTypography.caption(
                            locale,
                            size: 12,
                            color: MusnadColors.sabaeanRed,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr.title,
                          style: MusnadTypography.display(locale, size: 22),
                        ),
                        if (tr.excerpt != null && tr.excerpt!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            tr.excerpt!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: MusnadTypography.body(
                              locale,
                              size: 14,
                              color: MusnadColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${lead.author?.localizedName(locale) ?? ''} · ${lead.formattedDate()}',
                          style: MusnadTypography.caption(locale, size: 12),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              // Remaining articles as calm open hairline rows
              ...articles.skip(1).toList().asMap().entries.map((entry) {
                final idx = entry.key;
                final art = entry.value;
                final tr = art.publishedTranslation(locale);
                if (tr == null) return const SizedBox.shrink();
                return MusnadListRow(
                  locale: locale,
                  kicker: '${art.category?.localizedName(locale) ?? ''} · ${art.readingMinutes} ${s.pick('د', 'min')}',
                  title: tr.title,
                  subtitle: '${art.author?.localizedName(locale) ?? ''} · ${art.formattedDate()}',
                  verticalPadding: 14,
                  showDivider: idx < articles.length - 2,
                  trailing: SizedBox(
                    width: 88,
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
          ],
        );
      },
    );

    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: Text(s.journal)),
      body: content,
    );
  }
}
