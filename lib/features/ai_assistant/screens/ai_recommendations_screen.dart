import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/musnad_colors.dart';
import '../../../core/theme/musnad_design.dart';
import '../../../core/theme/musnad_typography.dart';
import '../../../domain/entities/civilization.dart';
import '../../../domain/entities/historical_site.dart';
import '../../../domain/repositories/content_repositories.dart';
import '../../../localization/app_locale_controller.dart';
import '../../../presentation/widgets/musnad_primitives.dart';
import '../../../presentation/widgets/section_header.dart';
import '../presentation/musnad_ai_controller.dart';
import '../presentation/widgets/ai_cards.dart';

class AiRecommendationsScreen extends StatefulWidget {
  const AiRecommendationsScreen({
    super.key,
    this.initialDocId,
    this.initialTitle,
  });

  final String? initialDocId;
  final String? initialTitle;

  @override
  State<AiRecommendationsScreen> createState() => _AiRecommendationsScreenState();
}

class _AiRecommendationsScreenState extends State<AiRecommendationsScreen> {
  final _topicCtrl = TextEditingController();
  String? _selectedDocId;
  String? _loadedLocale;
  Future<List<Object>>? _pickerFuture;

  @override
  void initState() {
    super.initState();
    _selectedDocId = widget.initialDocId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final loc = context.read<AppLocaleController>().localeCode;
      context.read<MusnadAiController>().loadRecommendations(
            docId: _selectedDocId ?? 'site:1',
            locale: loc,
          );
      _selectedDocId ??= 'site:1';
    });
  }

  @override
  void dispose() {
    _topicCtrl.dispose();
    super.dispose();
  }

  void _openRecordPicker(
    BuildContext context, {
    required String locale,
    required List<({String docId, String group, String label})> entries,
    required MusnadAiController aiCtrl,
  }) {
    final isEn = locale == 'en';
    showMusnadBottomSheet(
      context: context,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.88,
        minChildSize: 0.35,
        builder: (_, scrollCtrl) => ListView(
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
              isEn ? 'Choose Reference Record' : 'اختر عنصراً مرجعياً',
              style: MusnadTypography.heading(locale, size: 18),
            ),
            const SizedBox(height: 8),
            ...entries.asMap().entries.map((entry) {
              final e = entry.value;
              final selected = e.docId == _selectedDocId;
              return MusnadListRow(
                locale: locale,
                kicker: e.group,
                title: e.label,
                showDivider: entry.key < entries.length - 1,
                trailing: selected
                    ? const Icon(Icons.check_rounded, color: MusnadColors.sabaeanRed)
                    : const SizedBox.shrink(),
                onTap: () {
                  setState(() => _selectedDocId = e.docId);
                  aiCtrl.loadRecommendations(docId: e.docId, locale: locale);
                  Navigator.of(ctx).pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final aiCtrl = context.watch<MusnadAiController>();
    final heritage = context.read<HeritageRepository>();
    if (_loadedLocale != locale || _pickerFuture == null) {
      _loadedLocale = locale;
      _pickerFuture = Future.wait([
        heritage.getCivilizations(locale: locale),
        heritage.getSites(locale: locale),
      ]);
    }
    final resp = aiCtrl.recommendationResponse;

    final linked = (resp?.recommendations ?? const [])
        .where((r) => r.isHistoricallyLinked)
        .toList();
    final textOnly = (resp?.recommendations ?? const [])
        .where((r) => !r.isHistoricallyLinked)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEn ? 'Recommendations & Relations' : 'التوصيات والعلاقات',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MusnadSpace.screenX,
          MusnadSpace.xs,
          MusnadSpace.screenX,
          MusnadSpace.xl,
        ),
        children: [
          // Native bottom-sheet anchor picker (replaces raw web DropdownButtonFormField)
          FutureBuilder<List<Object>>(
            future: _pickerFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final civs = snapshot.data![0] as List<Civilization>;
              final sites = snapshot.data![1] as List<HistoricalSite>;
              final entries = <({String docId, String group, String label})>[
                ...civs.map((c) => (
                      docId: 'civilization:${c.id}',
                      group: isEn ? 'Kingdom' : 'حضارة',
                      label: c.localizedName(locale),
                    )),
                ...sites.map((s) => (
                      docId: 'site:${s.id}',
                      group: isEn ? 'Site' : 'موقع أثري',
                      label: s.localizedName(locale),
                    )),
              ];
              final current = entries.where((e) => e.docId == _selectedDocId).firstOrNull ??
                  (entries.isNotEmpty ? entries.first : null);

              return MusnadListRow(
                locale: locale,
                kicker: isEn ? 'Reference Record' : 'العنصر المرجعي',
                title: current?.label ?? (widget.initialTitle ?? '—'),
                trailing: const Icon(
                  Icons.unfold_more_rounded,
                  size: 20,
                  color: MusnadColors.sabaeanRed,
                ),
                onTap: () => _openRecordPicker(
                  context,
                  locale: locale,
                  entries: entries,
                  aiCtrl: aiCtrl,
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // Free-topic pill search
          MusnadSearchField(
            controller: _topicCtrl,
            hintText: isEn
                ? 'Or explore a topic with on-device TF-IDF…'
                : 'أو ابحث عن موضوع حر عبر TF-IDF…',
            onChanged: (_) => setState(() {}),
            onClear: () {
              _topicCtrl.clear();
              setState(() {});
            },
            onSubmitted: (v) {
              if (v.trim().isEmpty) return;
              aiCtrl.loadRecommendations(topic: v.trim(), locale: locale);
            },
            trailing: IconButton(
              onPressed: () {
                final t = _topicCtrl.text.trim();
                if (t.isEmpty) return;
                aiCtrl.loadRecommendations(topic: t, locale: locale);
              },
              icon: Icon(
                isEn ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
                size: 19,
                color: MusnadColors.sabaeanRed,
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (resp?.localizedNote(locale) != null)
            AiScientificDisclaimerBanner(
              locale: locale,
              text: resp!.localizedNote(locale)!,
            ),

          if (aiCtrl.isLoadingRecommendations)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(
                child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
              ),
            )
          else if (aiCtrl.recommendationError != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: EmptyStateView(
                locale: locale,
                icon: Icons.error_outline,
                title: isEn ? 'Failed to load recommendations' : 'تعذر تحميل التوصيات',
                message: aiCtrl.recommendationError,
              ),
            )
          else if (linked.isEmpty && textOnly.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: EmptyStateView(
                locale: locale,
                icon: Icons.hub_outlined,
                title: isEn ? 'No recommendations available' : 'لا توجد توصيات معروضة حالياً',
              ),
            )
          else ...[
            if (linked.isNotEmpty) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  const Icon(Icons.verified_outlined, size: 18, color: MusnadColors.olive),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      isEn
                          ? 'Documented Historical Relations (${linked.length})'
                          : 'علاقات تاريخية وأرشيفية موثقة (${linked.length})',
                      style: MusnadTypography.heading(locale, size: 16.2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...linked.asMap().entries.map((entry) => AiRecommendationCard(
                    item: entry.value,
                    locale: locale,
                    showDivider: entry.key < linked.length - 1,
                  )),
            ],
            if (textOnly.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(
                children: [
                  const Icon(Icons.text_snippet_outlined, size: 18, color: MusnadColors.info),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      isEn
                          ? 'TF-IDF Textual Similarity Only (${textOnly.length})'
                          : 'تشابه نصي (TF-IDF) فقط (${textOnly.length})',
                      style: MusnadTypography.heading(locale, size: 16.2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...textOnly.asMap().entries.map((entry) => AiRecommendationCard(
                    item: entry.value,
                    locale: locale,
                    showDivider: entry.key < textOnly.length - 1,
                  )),
            ],
          ],
        ],
      ),
    );
  }
}
