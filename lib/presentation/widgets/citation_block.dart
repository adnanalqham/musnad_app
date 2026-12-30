import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/external_link_helper.dart';
import '../../domain/entities/taxonomy_and_sources.dart';

/// Collapsible references block so detail pages stay calm and readable.
class CitationBlock extends StatelessWidget {
  const CitationBlock({
    super.key,
    required this.citations,
    required this.locale,
  });

  final List<SourceCitation> citations;
  final String locale;

  @override
  Widget build(BuildContext context) {
    if (citations.isEmpty) return const SizedBox.shrink();
    final p = context.musnad;
    final isAr = locale == 'ar';

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.hairline)),
      ),
      child: ExpansionTile(
        initiallyExpanded: false,
        title: Row(
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 18,
              color: p.accent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isAr
                    ? 'المصادر والمراجع (${citations.length})'
                    : 'Sources & References (${citations.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MusnadTypography.heading(locale, size: 15, color: p.text),
              ),
            ),
          ],
        ),
        children: List.generate(citations.length, (i) {
          final c = citations[i];
          final s = c.source;
          return Container(
            width: double.infinity,
            padding: EdgeInsets.only(
              top: i == 0 ? 4 : 12,
              bottom: i == citations.length - 1 ? 4 : 12,
            ),
            decoration: BoxDecoration(
              border: i == citations.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: p.hairline)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title,
                  style: MusnadTypography.body(
                    locale,
                    size: 13.8,
                    color: p.text,
                    weight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    s.authorOrInstitution,
                    if (s.year != null && s.year!.isNotEmpty) s.year!,
                    AppConstants.sourceTypeLabel(s.sourceType, locale),
                  ].join(' · '),
                  style: MusnadTypography.caption(locale, size: 12, color: p.textMuted),
                ),
                if (s.url != null && s.url!.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  InkWell(
                    onTap: () => showExternalReferenceSheet(
                      context,
                      locale: locale,
                      title: s.title,
                      url: s.url!,
                      note: s.localizedNotes(locale),
                    ),
                    child: Text(
                      isAr ? 'عرض الرابط الخارجي' : 'Open external reference',
                      style: MusnadTypography.caption(
                        locale,
                        size: 12,
                        color: p.accent,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }
}
