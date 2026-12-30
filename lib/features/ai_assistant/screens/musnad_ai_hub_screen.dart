import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/musnad_colors.dart';
import '../../../core/theme/musnad_design.dart';
import '../../../core/theme/musnad_typography.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../domain/entities/historical_site.dart';
import '../../../domain/repositories/content_repositories.dart';
import '../../../localization/app_locale_controller.dart';
import '../../../localization/app_strings.dart';
import '../../../presentation/entity_navigator.dart';
import '../../../presentation/saved_controller.dart';
import '../../../presentation/widgets/musnad_primitives.dart';
import '../../../presentation/widgets/section_header.dart';
import '../presentation/musnad_ai_controller.dart';
import '../presentation/widgets/ai_cards.dart';
import '../presentation/widgets/musnad_ai_icons.dart';
import 'ai_recommendations_screen.dart';
import 'musnad_ai_chat_screen.dart';
import 'visual_search_screen.dart';

class MusnadAiHubScreen extends StatefulWidget {
  const MusnadAiHubScreen({super.key});

  @override
  State<MusnadAiHubScreen> createState() => _MusnadAiHubScreenState();
}

class _MusnadAiHubScreenState extends State<MusnadAiHubScreen> {
  final _promptCtrl = TextEditingController();
  String? _loadedLocale;
  Future<List<HistoricalSite>>? _featuredSitesFuture;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  void _openChatWith(String query, String locale) {
    final q = query.trim();
    if (q.isNotEmpty) {
      context.read<MusnadAiController>().askQuestion(q, locale: locale);
      _promptCtrl.clear();
    }
    Navigator.of(context).push(
      musnadPageRoute(const MusnadAiChatScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final s = AppStrings(locale);
    final aiCtrl = context.watch<MusnadAiController>();
    final savedCtrl = context.watch<SavedController>();
    final heritage = context.read<HeritageRepository>();

    if (_loadedLocale != locale || _featuredSitesFuture == null) {
      _loadedLocale = locale;
      _featuredSitesFuture = heritage.getSites(locale: locale);
    }

    final suggestedQuestions = isEn
        ? const [
            'Tell me about Barran Temple in Marib',
            'What is the Kingdom of Saba?',
            'Difference between Saba and Himyar',
            'FITZ-SAB-01',
          ]
        : const [
            'حدثني عن معبد برّان',
            'ما هي مملكة سبأ؟',
            'ما الفرق بين سبأ وحِمير؟',
            'FITZ-SAB-01',
          ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: MusnadColors.obsidian,
        foregroundColor: MusnadColors.ivory,
        iconTheme: const IconThemeData(color: MusnadColors.ivory),
        title: const Row(
          children: [
            MusnadAiEmblemIcon(size: 23, color: MusnadColors.antiqueGold),
            SizedBox(width: 9),
            Text(
              'MUSNAD AI',
              style: TextStyle(
                color: MusnadColors.ivory,
                fontWeight: FontWeight.w700,
                fontSize: 17,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Seamless obsidian sanctuary header with integrated native composer pill
          MusnadDraftingBackdrop(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                MusnadSpace.screenX,
                MusnadSpace.xs,
                MusnadSpace.screenX,
                26,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AiOnDeviceStatusPill(
                    locale: locale,
                    isReady: aiCtrl.isReady,
                    isInitializing: aiCtrl.isInitializing,
                    onDark: true,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEn
                        ? 'Intelligent Heritage Assistant'
                        : 'المساعد التاريخي والأثري الذكي',
                    style: MusnadTypography.display(
                      locale,
                      size: isEn ? 27 : 25,
                      color: MusnadColors.surface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isEn
                        ? 'Source-backed Q&A, documented relation discovery, and experimental artifact comparison.'
                        : 'استرجاع مرتبط بالمصادر، توصيات بالعلاقات الموثقة، وبحث بصري تجريبي في الأرشيف.',
                    style: MusnadTypography.body(
                      locale,
                      size: 13.8,
                      color: MusnadColors.textOnDarkBody,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Native rounded pill composer with camera shortcut inside
                  Container(
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 5, 5, 5),
                    decoration: BoxDecoration(
                      color: MusnadColors.surface,
                      borderRadius: BorderRadius.circular(MusnadRadius.pill),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _promptCtrl,
                            onSubmitted: (v) => _openChatWith(v, locale),
                            decoration: InputDecoration(
                              hintText: isEn
                                  ? 'Ask about Saba, Barran, or a code…'
                                  : 'اسأل عن سبأ أو معبد برّان…',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).push(
                            musnadPageRoute(const VisualSearchScreen()),
                          ),
                          icon: const VisualScanVectorIcon(
                            size: 20,
                            color: MusnadColors.charcoal,
                          ),
                          tooltip: isEn ? 'Visual Search' : 'البحث البصري',
                        ),
                        IconButton.filled(
                          onPressed: () => _openChatWith(_promptCtrl.text, locale),
                          style: IconButton.styleFrom(
                            backgroundColor: MusnadColors.sabaeanRed,
                            foregroundColor: MusnadColors.ivory,
                            shape: const CircleBorder(),
                          ),
                          icon: Icon(
                            isEn ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
                            size: 19,
                          ),
                          tooltip: isEn ? 'Send question' : 'إرسال السؤال',
                        ),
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
                // Two sleek side-by-side capability tiles
                Row(
                  children: [
                    Expanded(
                      child: _CompactToolTile(
                        locale: locale,
                        icon: const VisualScanVectorIcon(
                          size: 24,
                          color: MusnadColors.sabaeanRed,
                        ),
                        title: isEn ? 'Visual Search' : 'البحث البصري',
                        subtitle: isEn ? 'Compare 26 plates' : 'مقارنة 26 لوحة',
                        actionLabel: isEn ? 'Start visual search' : 'بدء البحث البصري',
                        onTap: () => Navigator.of(context).push(
                          musnadPageRoute(const VisualSearchScreen()),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CompactToolTile(
                        locale: locale,
                        icon: const Icon(
                          Icons.hub_outlined,
                          size: 23,
                          color: MusnadColors.olive,
                        ),
                        title: isEn ? 'Relations' : 'التوصيات',
                        subtitle: isEn ? 'Links vs TF-IDF' : 'روابط وتشابه',
                        actionLabel: isEn ? 'Explore links' : 'استكشاف التوصيات',
                        onTap: () => Navigator.of(context).push(
                          musnadPageRoute(const AiRecommendationsScreen()),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Open conversation row
                MusnadListRow(
                  locale: locale,
                  leading: const Icon(
                    Icons.forum_outlined,
                    size: 22,
                    color: MusnadColors.charcoal,
                  ),
                  title: isEn ? 'Open conversation' : 'فتح المحادثة',
                  subtitle: aiCtrl.messages.isEmpty
                      ? (isEn
                          ? 'In-memory session linked to sources'
                          : 'جلسة مؤقتة بالذاكرة مرتبطة بالمصادر')
                      : (isEn
                          ? '${aiCtrl.messages.length} active messages'
                          : '${aiCtrl.messages.length} رسائل نشطة'),
                  onTap: () => Navigator.of(context).push(
                    musnadPageRoute(const MusnadAiChatScreen()),
                  ),
                ),

                const SizedBox(height: 22),
                Text(
                  isEn ? 'Suggested Queries' : 'أسئلة مقترحة',
                  style: MusnadTypography.heading(locale, size: 15.5),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: suggestedQuestions
                      .map((q) => ActionChip(
                            label: Text(q),
                            onPressed: () => _openChatWith(q, locale),
                          ))
                      .toList(),
                ),

                // Starter sites or recently saved items (open hairline list)
                const SizedBox(height: 24),
                Text(
                  savedCtrl.favorites.isNotEmpty
                      ? (isEn ? 'Recently Saved' : 'آخر المحفوظات')
                      : (isEn ? 'Explore Relations From' : 'استكشف العلاقات انطلاقاً من'),
                  style: MusnadTypography.heading(locale, size: 15.5),
                ),
                const SizedBox(height: 4),
                if (savedCtrl.favorites.isNotEmpty)
                  ...savedCtrl.favorites.take(3).toList().asMap().entries.map((e) {
                    final fav = e.value;
                    return MusnadListRow(
                      locale: locale,
                      leading: const Icon(
                        Icons.history_rounded,
                        size: 20,
                        color: MusnadColors.sabaeanRed,
                      ),
                      kicker: s.entityTypeLabel(fav.entityType),
                      title: fav.localizedTitle(locale),
                      showDivider: e.key < 2 && e.key < savedCtrl.favorites.length - 1,
                      onTap: () => openEntityDossier(
                        context,
                        entityType: fav.entityType,
                        entityId: fav.entityId,
                        locale: locale,
                      ),
                    );
                  })
                else
                  FutureBuilder<List<HistoricalSite>>(
                    future: _featuredSitesFuture,
                    builder: (context, snapshot) {
                      final sites = (snapshot.data ?? const []).take(3).toList();
                      return Column(
                        children: sites.asMap().entries.map((e) {
                          final st = e.value;
                          return MusnadListRow(
                            locale: locale,
                            leading: const Icon(
                              Icons.place_outlined,
                              size: 20,
                              color: MusnadColors.sabaeanRed,
                            ),
                            kicker: st.localizedGovernorate(locale),
                            title: st.localizedName(locale),
                            showDivider: e.key < sites.length - 1,
                            onTap: () => Navigator.of(context).push(
                              musnadPageRoute(
                                AiRecommendationsScreen(
                                  initialDocId: 'site:${st.id}',
                                  initialTitle: st.localizedName(locale),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),

                const SizedBox(height: 22),
                AiScientificDisclaimerBanner(
                  locale: locale,
                  text: isEn
                      ? '100% On-Device: TF-IDF retrieval, documented graph recommendations, and MobileNetV2-12 visual matching run locally with no internet and no server. No generative LLM is included.'
                      : 'يعمل محلياً بالكامل دون إنترنت أو خادم: الاسترجاع النصي (TF-IDF) والتوصيات والمطابقة البصرية (MobileNetV2-12) تُنفّذ على جهازك مباشرةً، بدون نموذج لغوي توليدي.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactToolTile extends StatelessWidget {
  const _CompactToolTile({
    required this.locale,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  final String locale;
  final Widget icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MusnadColors.surface,
      borderRadius: BorderRadius.circular(MusnadRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(MusnadRadius.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MusnadRadius.lg),
            border: Border.all(color: MusnadColors.borderHairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icon,
              const SizedBox(height: 12),
              Text(
                title,
                style: MusnadTypography.heading(locale, size: 15),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: MusnadTypography.caption(locale, size: 11.6),
              ),
              const SizedBox(height: 8),
              Text(
                actionLabel,
                style: TextStyle(
                  fontFamily: MusnadTypography.uiFamily(locale),
                  fontSize: 11.6,
                  fontWeight: FontWeight.w700,
                  color: MusnadColors.sabaeanRed,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
