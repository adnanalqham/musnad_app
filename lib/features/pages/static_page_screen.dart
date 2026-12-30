import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/external_link_helper.dart';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/taxonomy_and_sources.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../presentation/widgets/artifact_lightbox.dart';
import '../../presentation/widgets/editorial_html_view.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';

class StaticPageScreen extends StatelessWidget {
  const StaticPageScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final pagesRepo = context.read<PagesRepository>();
    final mediaRepo = context.read<MediaRepository>();

    return FutureBuilder<List<Object?>>(
      future: Future.wait([
        pagesRepo.getPageBySlug(slug),
        if (slug == 'credits') mediaRepo.getDocumentaryAssets() else Future.value(<MediaAsset>[]),
        if (slug == 'methodology') pagesRepo.getVerifiedSources() else Future.value(<SourceRecord>[]),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
            ),
          );
        }
        final page = snapshot.data![0] as PageRecord?;
        final mediaAssets = snapshot.data![1] as List<MediaAsset>;
        final sources = snapshot.data![2] as List<SourceRecord>;

        if (page == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyStateView(
              locale: locale,
              icon: Icons.description_outlined,
              title: isEn ? 'Page not found' : 'الصفحة غير متاحة',
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(title: Text(page.localizedTitle(locale))),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              MusnadSpace.sm,
              MusnadSpace.screenX,
              MusnadSpace.xl,
            ),
            children: [
              Text(
                page.localizedTitle(locale),
                style: MusnadTypography.display(locale, size: 27),
              ),
              if (page.localizedSubtitle(locale) != null &&
                  page.localizedSubtitle(locale)!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  page.localizedSubtitle(locale)!,
                  style: MusnadTypography.body(
                    locale,
                    size: 15,
                    color: MusnadColors.textSecondary,
                  ),
                ),
              ],
              if (page.lastReviewedAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${isEn ? 'Last reviewed:' : 'آخر مراجعة:'} ${page.lastReviewedAt!.split(' ').first}',
                  style: MusnadTypography.caption(locale, size: 12),
                ),
              ],
              const SizedBox(height: 18),
              EditorialHtmlView(html: page.localizedBody(locale), locale: locale),

              if (slug == 'credits' && mediaAssets.isNotEmpty) ...[
                const SizedBox(height: 28),
                Text(
                  isEn
                      ? 'Documentary Media Register (${mediaAssets.length})'
                      : 'سجل الصور الوثائقية (${mediaAssets.length})',
                  style: MusnadTypography.heading(locale, size: 18.5),
                ),
                const SizedBox(height: 8),
                ...mediaAssets.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final m = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    kicker: [
                      if (m.licenseName != null) m.licenseName!,
                      if (m.accessedAt != null) m.accessedAt!,
                    ].join(' · '),
                    title: m.localizedTitle(locale),
                    subtitle: '${m.creator ?? ''} — ${m.sourceInstitution ?? ''}',
                    showDivider: idx < mediaAssets.length - 1,
                    leading: SizedBox(
                      width: 64,
                      child: MediaPlate(
                        media: m,
                        locale: locale,
                        aspectRatio: 1,
                        useThumbnail: true,
                        forceContain: true,
                        borderRadius: MusnadRadius.sm,
                      ),
                    ),
                    trailing: m.sourceUrl != null && m.sourceUrl!.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 18,
                              color: MusnadColors.info,
                            ),
                            onPressed: () => showExternalReferenceSheet(
                              context,
                              locale: locale,
                              title: m.localizedTitle(locale),
                              url: m.sourceUrl!,
                              note: m.attributionText,
                            ),
                          )
                        : const SizedBox.shrink(),
                    onTap: () => ArtifactLightbox.show(
                      context,
                      media: m,
                      locale: locale,
                      dateNote: m.locationNote,
                    ),
                  );
                }),
              ],

              if (slug == 'methodology' && sources.isNotEmpty) ...[
                const SizedBox(height: 28),
                Text(
                  isEn
                      ? 'Core Reference Register (${sources.length})'
                      : 'سجل المراجع المعتمدة (${sources.length})',
                  style: MusnadTypography.heading(locale, size: 18.5),
                ),
                const SizedBox(height: 8),
                ...sources.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final src = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    title: '${src.title} ${src.year != null ? '(${src.year})' : ''}',
                    subtitle: src.authorOrInstitution,
                    showDivider: idx < sources.length - 1,
                    trailing: src.url != null && src.url!.isNotEmpty
                        ? const Icon(
                            Icons.open_in_new_rounded,
                            size: 18,
                            color: MusnadColors.info,
                          )
                        : const SizedBox.shrink(),
                    onTap: src.url != null && src.url!.isNotEmpty
                        ? () => showExternalReferenceSheet(
                              context,
                              locale: locale,
                              title: src.title,
                              url: src.url!,
                              note: src.localizedNotes(locale),
                            )
                        : null,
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
