import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/musnad_colors.dart';
import '../../../../core/theme/musnad_design.dart';
import '../../../../core/theme/musnad_typography.dart';
import '../../../../core/utils/external_link_helper.dart';
import '../../../../domain/entities/ai_models.dart';
import '../../../../localization/app_strings.dart';
import '../../../../presentation/entity_navigator.dart';
import '../../../../presentation/widgets/musnad_primitives.dart';
import '../musnad_ai_controller.dart';

class AiScientificDisclaimerBanner extends StatelessWidget {
  const AiScientificDisclaimerBanner({
    super.key,
    required this.locale,
    required this.text,
    this.isWarning = false,
  });

  final String locale;
  final String text;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return MusnadInlineNotice(
      locale: locale,
      text: text,
      isWarning: isWarning,
      icon: isWarning ? Icons.policy_outlined : Icons.verified_outlined,
    );
  }
}

/// Calm status indicator confirming 100% local on-device operation.
class AiOnDeviceStatusPill extends StatelessWidget {
  const AiOnDeviceStatusPill({
    super.key,
    required this.locale,
    this.isReady = true,
    this.isInitializing = false,
    this.onDark = false,
  });

  final String locale;
  final bool isReady;
  final bool isInitializing;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final isEn = locale == 'en';
    final (Color dot, String label) = isInitializing
        ? (
            MusnadColors.antiqueGold,
            isEn ? 'Loading local index…' : 'جارٍ تجهيز الفهرس المحلي…',
          )
        : isReady
            ? (
                MusnadColors.olive,
                isEn
                    ? 'Runs on-device · Offline'
                    : 'يعمل محلياً على جهازك دون إنترنت',
              )
            : (
                MusnadColors.antiqueGold,
                isEn
                    ? 'On-device · Offline'
                    : 'يعمل محلياً دون إنترنت',
              );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.08)
            : MusnadColors.ivorySoft,
        borderRadius: BorderRadius.circular(MusnadRadius.pill),
        border: Border.all(
          color: onDark
              ? MusnadColors.antiqueGold.withValues(alpha: 0.35)
              : MusnadColors.borderHairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: MusnadTypography.uiFamily(locale),
                fontSize: 11.2,
                fontWeight: FontWeight.w600,
                color: onDark ? MusnadColors.ivory : MusnadColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Open-surface retrieved entity row (zero box-in-box nesting).
class AiEntityResultCard extends StatelessWidget {
  const AiEntityResultCard({
    super.key,
    required this.hit,
    required this.locale,
  });

  final AiSearchHit hit;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(locale);
    final thumb = hit.mediaThumbPath ?? hit.mediaAssetPath;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.only(top: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: MusnadColors.borderHairline)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(MusnadRadius.sm),
        onTap: () => openEntityDossier(
          context,
          entityType: hit.entityType,
          entityId: hit.entityId,
          locale: locale,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(MusnadRadius.sm),
              child: Container(
                width: 56,
                height: 56,
                color: MusnadColors.plinth,
                child: thumb != null && thumb.isNotEmpty
                    ? Image.asset(
                        thumb,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.museum_outlined,
                          color: MusnadColors.textMuted,
                        ),
                      )
                    : const Icon(
                        Icons.menu_book_outlined,
                        color: MusnadColors.sabaeanRed,
                        size: 20,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.entityTypeLabel(hit.entityType),
                          style: MusnadTypography.caption(
                            locale,
                            size: 11,
                            color: MusnadColors.sabaeanRed,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (hit.similarityScore > 0)
                        Text(
                          '${(hit.similarityScore * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: MusnadColors.charcoal,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hit.localizedTitle(locale),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MusnadTypography.heading(locale, size: 14.2),
                  ),
                  if (hit.snippet.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      hit.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: MusnadTypography.caption(
                        locale,
                        size: 11.8,
                        color: MusnadColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () => showAiDocumentDetailSheet(
                      context,
                      docId: hit.docId,
                      entityType: hit.entityType,
                      entityId: hit.entityId,
                      title: hit.localizedTitle(locale),
                      locale: locale,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        locale == 'en'
                            ? 'Verified sources & provenance'
                            : 'التوثيق والمصادر',
                        style: TextStyle(
                          fontFamily: MusnadTypography.uiFamily(locale),
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: MusnadColors.olive,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hairline citation list without heavy outer card borders.
class AiCitationListCard extends StatelessWidget {
  const AiCitationListCard({
    super.key,
    required this.citations,
    required this.locale,
  });

  final List<AiCitation> citations;
  final String locale;

  @override
  Widget build(BuildContext context) {
    if (citations.isEmpty) return const SizedBox.shrink();
    final isEn = locale == 'en';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: MusnadColors.borderHairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.menu_book_outlined,
                size: 14.5,
                color: MusnadColors.sabaeanRed,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isEn
                      ? 'Sources & Citations (${citations.length})'
                      : 'المصادر والمراجع (${citations.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MusnadTypography.caption(
                    locale,
                    size: 11.6,
                    color: MusnadColors.charcoal,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ...citations.take(4).map((c) => Padding(
                padding: const EdgeInsets.only(top: 3),
                child: InkWell(
                  onTap: (c.url != null && c.url!.isNotEmpty)
                      ? () => showExternalReferenceSheet(
                            context,
                            locale: locale,
                            title: c.title,
                            url: c.url!,
                            note: c.authorOrInstitution,
                          )
                      : null,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Icon(
                          Icons.circle,
                          size: 4,
                          color: MusnadColors.antiqueGold,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          [
                            c.title,
                            if (c.year != null && c.year!.isNotEmpty) '(${c.year})',
                            if (c.isInherited)
                              isEn
                                  ? '· inherited${c.localizedInheritedTitle(locale) != null ? " (${c.localizedInheritedTitle(locale)})" : ""}'
                                  : '· موروث${c.localizedInheritedTitle(locale) != null ? " (${c.localizedInheritedTitle(locale)})" : ""}',
                          ].join(' '),
                          style: MusnadTypography.caption(
                            locale,
                            size: 11.5,
                            color: c.url != null && c.url!.isNotEmpty
                                ? MusnadColors.info
                                : MusnadColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

/// Open hairline recommendation row clearly distinguishing relation vs TF-IDF match.
class AiRecommendationCard extends StatelessWidget {
  const AiRecommendationCard({
    super.key,
    required this.item,
    required this.locale,
    this.showDivider = true,
  });

  final AiRecommendationItem item;
  final String locale;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(locale);
    final isEn = locale == 'en';
    final badgeColor = item.isHistoricallyLinked ? MusnadColors.olive : MusnadColors.info;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: MusnadColors.borderHairline))
            : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(MusnadRadius.sm),
        onTap: () => openEntityDossier(
          context,
          entityType: item.entityType,
          entityId: item.entityId,
          locale: locale,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(MusnadRadius.sm),
              child: Container(
                width: 58,
                height: 58,
                color: MusnadColors.plinth,
                child: item.mediaAssetPath != null && item.mediaAssetPath!.isNotEmpty
                    ? Image.asset(
                        item.mediaAssetPath!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.museum_outlined,
                          color: MusnadColors.textMuted,
                        ),
                      )
                    : const Icon(
                        Icons.menu_book_outlined,
                        color: MusnadColors.sabaeanRed,
                        size: 20,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        s.entityTypeLabel(item.entityType),
                        style: MusnadTypography.caption(
                          locale,
                          size: 11.2,
                          color: MusnadColors.sabaeanRed,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '· ${item.isHistoricallyLinked ? (isEn ? "Documented" : "علاقة موثقة") : (isEn ? "Text Match" : "تشابه نصي")}',
                        style: TextStyle(
                          fontFamily: MusnadTypography.uiFamily(locale),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.localizedTitle(locale),
                    style: MusnadTypography.heading(locale, size: 15),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.localizedReason(locale),
                    style: MusnadTypography.caption(
                      locale,
                      size: 11.8,
                      color: MusnadColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${isEn ? 'Text' : 'نصي'}: ${(item.textSimilarity * 100).toStringAsFixed(0)}%',
                        style: MusnadTypography.caption(locale, size: 11.2),
                      ),
                      Text(
                        '${isEn ? 'Relation' : 'علاقة'}: ${(item.graphRelationScore * 100).toStringAsFixed(0)}%',
                        style: MusnadTypography.caption(locale, size: 11.2),
                      ),
                      InkWell(
                        onTap: () => showAiDocumentDetailSheet(
                          context,
                          docId: item.docId,
                          entityType: item.entityType,
                          entityId: item.entityId,
                          title: item.localizedTitle(locale),
                          locale: locale,
                        ),
                        child: Text(
                          isEn ? 'Sources' : 'المصادر',
                          style: TextStyle(
                            fontFamily: MusnadTypography.uiFamily(locale),
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                            color: MusnadColors.olive,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (item.citations.isNotEmpty)
                    AiCitationListCard(
                      citations: item.citations,
                      locale: locale,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showAiDocumentDetailSheet(
  BuildContext context, {
  required String docId,
  required String entityType,
  required int entityId,
  required String title,
  required String locale,
}) async {
  final ctrl = context.read<MusnadAiController>();
  final s = AppStrings(locale);
  final isEn = locale == 'en';
  final future = ctrl.fetchDocumentDetail(docId);

  await showMusnadBottomSheet(
    context: context,
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        builder: (_, scrollCtrl) {
          return ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              MusnadSpace.md,
              MusnadSpace.screenX,
              MusnadSpace.lg,
            ),
            children: [
              const MusnadSheetHandle(),
              Text(
                s.entityTypeLabel(entityType),
                style: MusnadTypography.caption(
                  locale,
                  size: 11.5,
                  color: MusnadColors.sabaeanRed,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(title, style: MusnadTypography.heading(locale, size: 19)),
              const SizedBox(height: 14),
              FutureBuilder<AiDocumentDetail?>(
                future: future,
                builder: (_, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: MusnadColors.sabaeanRed,
                        ),
                      ),
                    );
                  }
                  final detail = snap.data;
                  if (detail == null) {
                    return MusnadInlineNotice(
                      locale: locale,
                      text: isEn
                          ? 'Additional provenance summary was not found in the local index for ($docId). Open the full dossier below.'
                          : 'لم يُعثر على ملخص توثيق إضافي في الفهرس المحلي للسجل ($docId). يمكنك فتح الملف الكامل أدناه.',
                    );
                  }

                  final evLabel = switch (detail.evidenceLevel) {
                    'documented_direct' => isEn ? 'Direct citation' : 'استشهاد مباشر موثق',
                    'documented_inherited' => isEn ? 'Inherited citation' : 'استشهاد موروث',
                    _ => isEn ? 'Provenance metadata' : 'بيانات مصدر أرشيفية',
                  };

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        evLabel,
                        style: MusnadTypography.caption(
                          locale,
                          size: 11.8,
                          color: MusnadColors.olive,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (detail.localizedSummary(locale).isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          detail.localizedSummary(locale),
                          style: MusnadTypography.body(locale, size: 13.8),
                        ),
                      ],
                      if (detail.resolvedCitations.isNotEmpty)
                        AiCitationListCard(
                          citations: detail.resolvedCitations,
                          locale: locale,
                        ),
                      if (detail.provenance != null &&
                          detail.provenance!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          isEn ? 'Provenance & Metadata' : 'المصدر والبيانات الوصفية',
                          style: MusnadTypography.heading(locale, size: 14.5),
                        ),
                        const SizedBox(height: 4),
                        ...detail.provenance!.entries
                            .where((e) =>
                                e.value != null &&
                                e.value.toString().trim().isNotEmpty &&
                                e.value is! List)
                            .map((e) => MusnadSpecRow(
                                  label: e.key,
                                  value: e.value.toString(),
                                  locale: locale,
                                )),
                      ],
                      if (detail.relations.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          isEn
                              ? 'Documented Relations (${detail.relations.length})'
                              : 'العلاقات الموثقة (${detail.relations.length})',
                          style: MusnadTypography.heading(locale, size: 14.5),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: detail.relations.take(10).map((rel) {
                            final relId = rel.targetEntityId;
                            return ActionChip(
                              label: Text(
                                rel.localizedTitle(locale),
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onPressed: (rel.targetType != null && relId != null)
                                  ? () {
                                      Navigator.of(ctx).pop();
                                      openEntityDossier(
                                        context,
                                        entityType: rel.targetType!,
                                        entityId: relId,
                                        locale: locale,
                                      );
                                    }
                                  : null,
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  openEntityDossier(
                    context,
                    entityType: entityType,
                    entityId: entityId,
                    locale: locale,
                  );
                },
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: Text(
                  isEn
                      ? 'Open Full Dossier'
                      : 'فتح الملف الكامل محلياً',
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
