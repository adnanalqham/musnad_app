import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/external_link_helper.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/entities/inscription.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import 'inscription_detail_screen.dart';

class MusnadScreen extends StatefulWidget {
  const MusnadScreen({super.key, this.embedded = true});
  final bool embedded;

  @override
  State<MusnadScreen> createState() => _MusnadScreenState();
}

class _MusnadScreenState extends State<MusnadScreen> {
  String _draft = '\u{10A6A}\u{10A68}\u{10A71}\u{10A7D}\u{10A63}\u{10A6A}\u{10A6C}\u{10A75}';
  MusnadLetter? _selectedLetter;

  void _appendGlyph(MusnadLetter ltr) {
    setState(() {
      _draft += ltr.glyph;
      _selectedLetter = ltr;
    });
  }

  void _backspace() {
    if (_draft.isEmpty) return;
    final runes = _draft.runes.toList();
    runes.removeLast();
    setState(() => _draft = String.fromCharCodes(runes));
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final repo = context.read<EpigraphyRepository>();

    final body = FutureBuilder<List<Object>>(
      future: Future.wait([
        repo.getAlphabet(includeDivider: true),
        repo.getInscriptions(),
        repo.getEpigraphyDatabases(),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
          );
        }
        final letters = snapshot.data![0] as List<MusnadLetter>;
        final inscriptions = snapshot.data![1] as List<Inscription>;
        final databases = snapshot.data![2] as List<EpigraphyDatabase>;

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            // Seamless obsidian workshop header with interactive specimen bar built-in
            MusnadDraftingBackdrop(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  MusnadSpace.screenX,
                  MusnadSpace.xs,
                  MusnadSpace.screenX,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isEn
                          ? '29 consonantal letters carved in stone and bronze.'
                          : '29 حرفاً صامتاً نُقشت على الحجر والبرونز.',
                      style: MusnadTypography.body(
                        locale,
                        size: 13.8,
                        color: MusnadColors.textOnDarkBody,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: MusnadColors.obsidianElevated,
                        borderRadius: BorderRadius.circular(MusnadRadius.lg),
                        border: Border.all(
                          color: MusnadColors.antiqueGold.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isEn ? 'Specimen Bar' : 'شريط المعاينة التفاعلي',
                                  style: MusnadTypography.caption(
                                    locale,
                                    size: 11.4,
                                    color: MusnadColors.antiqueGoldSoft,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _backspace,
                                icon: const Icon(Icons.backspace_outlined, size: 18),
                                color: MusnadColors.ivory,
                                visualDensity: VisualDensity.compact,
                                tooltip: isEn ? 'Backspace' : 'تراجع',
                              ),
                              IconButton(
                                onPressed: () => setState(() => _draft = ''),
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                color: MusnadColors.ivory,
                                visualDensity: VisualDensity.compact,
                                tooltip: isEn ? 'Clear' : 'مسح',
                              ),
                              IconButton(
                                onPressed: _draft.isEmpty
                                    ? null
                                    : () async {
                                        await Clipboard.setData(ClipboardData(text: _draft));
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                isEn
                                                    ? 'Musnad text copied.'
                                                    : 'تم نسخ النص المسندي.',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                color: MusnadColors.antiqueGoldSoft,
                                visualDensity: VisualDensity.compact,
                                tooltip: isEn ? 'Copy' : 'نسخ',
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Container(
                            constraints: const BoxConstraints(minHeight: 46),
                            alignment: Alignment.centerRight,
                            child: Directionality(
                              textDirection: TextDirection.rtl,
                              child: SelectableText(
                                _draft.isEmpty ? '—' : _draft,
                                style: MusnadTypography.musnad(
                                  size: 30,
                                  color: MusnadColors.surface,
                                  letterSpacing: 1.4,
                                ),
                              ),
                            ),
                          ),
                          if (_selectedLetter != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.only(top: 8),
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: MusnadColors.borderDarkHairline),
                                ),
                              ),
                              child: Text(
                                '${_selectedLetter!.glyph}  ${_selectedLetter!.nameAr} · ${_selectedLetter!.nameEn} (${_selectedLetter!.translit}) · ${_selectedLetter!.codePoint}',
                                style: MusnadTypography.caption(
                                  locale,
                                  size: 11.6,
                                  color: MusnadColors.textOnDarkMuted,
                                ),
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

            Padding(
              padding: const EdgeInsets.fromLTRB(
                MusnadSpace.screenX,
                22,
                MusnadSpace.screenX,
                MusnadSpace.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEn ? 'Alphabet Keyboard' : 'لوحة حروف المسند',
                    style: MusnadTypography.heading(locale, size: 18),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isEn
                        ? 'Tap any letter to compose above (right-to-left).'
                        : 'اضغط على أي حرف لإضافته في شريط المعاينة (من اليمين لليسار).',
                    style: MusnadTypography.caption(locale, size: 12.2),
                  ),
                  const SizedBox(height: 12),

                  // Clean tactile rounded key tiles on ivory
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: letters.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 5,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.80,
                      ),
                      itemBuilder: (_, idx) {
                        final l = letters[idx];
                        final isSelected = _selectedLetter?.codePoint == l.codePoint;
                        return Material(
                          color: isSelected
                              ? MusnadColors.charcoal
                              : (l.isWordDivider
                                  ? MusnadColors.surfaceMuted
                                  : MusnadColors.surface),
                          borderRadius: BorderRadius.circular(MusnadRadius.md),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(MusnadRadius.md),
                            onTap: () => _appendGlyph(l),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(MusnadRadius.md),
                                border: Border.all(
                                  color: isSelected
                                      ? MusnadColors.charcoal
                                      : MusnadColors.borderHairline,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    l.glyph,
                                    style: MusnadTypography.musnad(
                                      size: 26,
                                      color: isSelected
                                          ? MusnadColors.ivory
                                          : (l.isWordDivider
                                              ? MusnadColors.sabaeanRed
                                              : MusnadColors.charcoal),
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l.isWordDivider
                                        ? (isEn ? 'Div.' : 'فاصل')
                                        : (isEn ? l.translit : l.arabicEquiv),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? MusnadColors.antiqueGoldSoft
                                          : MusnadColors.sabaeanRed,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Open-surface Inscriptions corpus
                  const SizedBox(height: 30),
                  Text(
                    isEn
                        ? 'Cataloged Inscriptions (${inscriptions.length})'
                        : 'النقوش الموثقة (${inscriptions.length})',
                    style: MusnadTypography.heading(locale, size: 18.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isEn
                        ? 'Reading limits are stated openly alongside museum references.'
                        : 'نوضح حدود القراءة العلمية بصراحة مع المصدر المتحفي.',
                    style: MusnadTypography.caption(locale, size: 12.2),
                  ),
                  const SizedBox(height: 10),
                  ...inscriptions.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final ins = entry.value;
                    return MusnadListRow(
                      locale: locale,
                      kicker: [
                        ins.code,
                        if (ins.localizedDate(locale) != null) ins.localizedDate(locale)!,
                      ].join(' · '),
                      title: ins.localizedTitle(locale),
                      subtitle: ins.localizedTranslation(locale),
                      verticalPadding: 14,
                      showDivider: idx < inscriptions.length - 1,
                      leading: ins.media != null
                          ? SizedBox(
                              width: 72,
                              child: MediaPlate(
                                media: ins.media,
                                locale: locale,
                                aspectRatio: 1,
                                useThumbnail: true,
                                forceContain: true,
                                borderRadius: MusnadRadius.md,
                              ),
                            )
                          : null,
                      onTap: () => Navigator.of(context).push(
                        musnadPageRoute(InscriptionDetailScreen(inscriptionId: ins.id)),
                      ),
                    );
                  }),

                  // Academic Databases (open hairline list)
                  const SizedBox(height: 28),
                  Text(
                    isEn ? 'Academic Epigraphy Corpora' : 'المدونات والمعاجم العلمية',
                    style: MusnadTypography.heading(locale, size: 18),
                  ),
                  const SizedBox(height: 6),
                  ...databases.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final db = entry.value;
                    return MusnadListRow(
                      locale: locale,
                      kicker: db.institution,
                      title: db.name,
                      subtitle: db.localizedDesc(locale),
                      showDivider: idx < databases.length - 1,
                      trailing: const Icon(
                        Icons.open_in_new_rounded,
                        size: 18,
                        color: MusnadColors.sabaeanRed,
                      ),
                      onTap: () => showExternalReferenceSheet(
                        context,
                        locale: locale,
                        title: db.name,
                        url: db.url,
                        note: db.institution,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(isEn ? 'Musnad & Epigraphy' : 'المسند والنقوش')),
      body: body,
    );
  }
}
