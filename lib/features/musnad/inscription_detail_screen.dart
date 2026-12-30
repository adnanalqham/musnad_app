import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/external_link_helper.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../presentation/widgets/citation_block.dart';
import '../../presentation/widgets/favorite_bookmark_bar.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import '../civilizations/civilization_detail_screen.dart';
import '../sites/site_detail_screen.dart';

/// Clean Inscription Detail: photo, Musnad script, translation, simple explanation,
/// and collapsible technical/provenance details + references.
class InscriptionDetailScreen extends StatelessWidget {
  const InscriptionDetailScreen({super.key, required this.inscriptionId});
  final int inscriptionId;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final repo = context.read<EpigraphyRepository>();

    return FutureBuilder<InscriptionDetail?>(
      future: repo.getInscriptionById(inscriptionId),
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
              title: isEn ? 'Inscription not found' : 'النقش غير موجود',
            ),
          );
        }

        final ins = detail.inscription;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              ins.localizedTitle(locale),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              FavoriteBookmarkBar(
                entityType: AppConstants.entityInscription,
                entityId: ins.id,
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
                media: ins.media,
                locale: locale,
                aspectRatio: 4 / 3,
                forceContain: true,
                enableLightbox: true,
                borderRadius: MusnadRadius.lg,
              ),
              const SizedBox(height: 16),
              Text(
                ins.localizedTitle(locale),
                style: MusnadTypography.display(locale, size: 23, color: p.text),
              ),
              if (ins.musnadText != null && ins.musnadText!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: MusnadColors.obsidian,
                    borderRadius: BorderRadius.circular(MusnadRadius.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: SelectableText(
                          ins.musnadText!,
                          style: MusnadTypography.musnad(
                            size: 27,
                            color: MusnadColors.surface,
                            height: 1.55,
                          ),
                        ),
                      ),
                      if (ins.transliteration != null &&
                          ins.transliteration!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: SelectableText(
                            ins.transliteration!,
                            style: const TextStyle(
                              fontSize: 13.8,
                              fontStyle: FontStyle.italic,
                              color: MusnadColors.antiqueGoldSoft,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              if (ins.localizedTranslation(locale) != null) ...[
                const SizedBox(height: 20),
                Text(
                  isEn ? 'Translation' : 'الترجمة',
                  style: MusnadTypography.heading(locale, size: 17, color: p.text),
                ),
                const SizedBox(height: 6),
                Text(
                  ins.localizedTranslation(locale)!,
                  style: MusnadTypography.body(
                    locale,
                    size: 15,
                    color: p.text,
                    height: 1.6,
                  ),
                ),
              ],

              if (ins.localizedNote(locale) != null) ...[
                const SizedBox(height: 16),
                Text(
                  isEn ? 'Explanation' : 'شرح مبسط',
                  style: MusnadTypography.heading(locale, size: 17, color: p.text),
                ),
                const SizedBox(height: 6),
                Text(
                  ins.localizedNote(locale)!,
                  style: MusnadTypography.body(
                    locale,
                    size: 14.4,
                    color: p.textSecondary,
                    height: 1.58,
                  ),
                ),
              ],

              if (ins.civilization != null || ins.site != null) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (ins.civilization != null)
                      ActionChip(
                        label: Text(ins.civilization!.localizedName(locale)),
                        onPressed: () => Navigator.of(context).push(
                          musnadPageRoute(
                            CivilizationDetailScreen(
                              civilizationId: ins.civilization!.id,
                            ),
                          ),
                        ),
                      ),
                    if (ins.site != null)
                      ActionChip(
                        label: Text(ins.site!.localizedName(locale)),
                        onPressed: () => Navigator.of(context).push(
                          musnadPageRoute(
                            SiteDetailScreen(siteId: ins.site!.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              const SizedBox(height: 20),
              // Progressive disclosure for museum facts, reading limits, external corpus
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.hairline)),
                ),
                child: ExpansionTile(
                  title: Text(
                    isEn ? 'Details' : 'تفاصيل النقش',
                    style: MusnadTypography.heading(locale, size: 15, color: p.text),
                  ),
                  children: [
                    if (ins.localizedMaterial(locale) != null)
                      MusnadSpecRow(
                        label: isEn ? 'Material' : 'المادة',
                        value: ins.localizedMaterial(locale)!,
                        locale: locale,
                      ),
                    if (ins.localizedDate(locale) != null)
                      MusnadSpecRow(
                        label: isEn ? 'Date' : 'التأريخ',
                        value: ins.localizedDate(locale)!,
                        locale: locale,
                      ),
                    if (ins.localizedLocation(locale) != null)
                      MusnadSpecRow(
                        label: isEn ? 'Museum' : 'مكان الحفظ',
                        value: ins.localizedLocation(locale)!,
                        locale: locale,
                        showDivider: ins.localizedLimits(locale) != null,
                      ),
                    if (ins.localizedLimits(locale) != null) ...[
                      const SizedBox(height: 10),
                      MusnadInlineNotice(
                        locale: locale,
                        text: ins.localizedLimits(locale)!,
                      ),
                    ],
                    if (ins.externalCorpusUrl != null &&
                        ins.externalCorpusUrl!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => showExternalReferenceSheet(
                            context,
                            locale: locale,
                            title: ins.localizedTitle(locale),
                            url: ins.externalCorpusUrl!,
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: Text(
                            isEn ? 'External record' : 'المرجع الخارجي',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              CitationBlock(citations: detail.citations, locale: locale),
            ],
          ),
        );
      },
    );
  }
}
