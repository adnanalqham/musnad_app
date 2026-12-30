import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/entity_navigator.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  String _query = '';
  String? _typeFilter;

  static const _types = [
    AppConstants.entityCivilization,
    AppConstants.entitySite,
    AppConstants.entityInscription,
    AppConstants.entityArticle,
    AppConstants.entityBook,
    AppConstants.entityFigure,
    AppConstants.entityArtifact,
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final repo = context.read<SearchRepository>();

    return Scaffold(
      appBar: AppBar(title: Text(s.search)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              MusnadSpace.xs,
              MusnadSpace.screenX,
              MusnadSpace.sm,
            ),
            child: MusnadSearchField(
              controller: _ctrl,
              autofocus: true,
              hintText: s.pick(
                'ابحث عن سبأ، مأرب، شبام، نقش، مؤلف…',
                'Search Saba, Marib, Shibam, inscription…',
              ),
              onChanged: (v) => setState(() => _query = v),
              onClear: () {
                _ctrl.clear();
                setState(() => _query = '');
              },
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: MusnadSpace.screenX),
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: Text(s.all),
                  selected: _typeFilter == null,
                  onSelected: (_) => setState(() => _typeFilter = null),
                ),
                const SizedBox(width: 6),
                ..._types.map((t) => Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(s.entityTypeLabel(t)),
                        selected: _typeFilter == t,
                        onSelected: (_) => setState(
                          () => _typeFilter = _typeFilter == t ? null : t,
                        ),
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _query.trim().isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.travel_explore_outlined,
                            size: 38,
                            color: MusnadColors.antiqueGold,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.pick(
                              'بحث محلي فوري في كامل الأرشيف',
                              'Instant offline search across the archive',
                            ),
                            textAlign: TextAlign.center,
                            style: MusnadTypography.heading(locale, size: 17),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.pick(
                              'يدعم العربية دون تشكيل، الإنجليزية، رموز النقوش، وحروف المسند.',
                              'Supports normalized Arabic, English, inscription codes, and Musnad script.',
                            ),
                            textAlign: TextAlign.center,
                            style: MusnadTypography.caption(locale, size: 12.8),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: (locale == 'en'
                                    ? const ['Saba', 'Marib', 'Shibam', 'FITZ-SAB-01', 'Socotra', 'Astrolabe']
                                    : const ['سبأ', 'مارب', 'شبام', 'FITZ-SAB-01', 'سقطرى', 'أسطرلاب'])
                                .map((q) => ActionChip(
                                      label: Text(q),
                                      onPressed: () {
                                        _ctrl.text = q;
                                        setState(() => _query = q);
                                      },
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  )
                : FutureBuilder<List<SearchResultItem>>(
                    future: repo.search(_query, entityType: _typeFilter, locale: locale),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
                        );
                      }
                      final results = snapshot.data!;
                      if (results.isEmpty) {
                        return EmptyStateView(
                          locale: locale,
                          icon: Icons.search_off_rounded,
                          title: s.noResults,
                          message: s.tryDifferentFilter,
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          MusnadSpace.screenX,
                          MusnadSpace.xxs,
                          MusnadSpace.screenX,
                          MusnadSpace.xl,
                        ),
                        itemCount: results.length,
                        itemBuilder: (context, idx) {
                          final item = results[idx];
                          return MusnadListRow(
                            locale: locale,
                            kicker: s.entityTypeLabel(item.entityType),
                            title: item.localizedTitle(locale),
                            subtitle: item.localizedSubtitle(locale),
                            showDivider: idx < results.length - 1,
                            leading: item.thumbAssetPath != null &&
                                    item.thumbAssetPath!.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(MusnadRadius.sm),
                                    child: Container(
                                      width: 52,
                                      height: 52,
                                      color: MusnadColors.plinth,
                                      child: Image.asset(
                                        item.thumbAssetPath!,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  )
                                : Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: MusnadColors.surfaceMuted,
                                      borderRadius: BorderRadius.circular(MusnadRadius.sm),
                                    ),
                                    child: const Icon(
                                      Icons.menu_book_outlined,
                                      color: MusnadColors.sabaeanRed,
                                      size: 20,
                                    ),
                                  ),
                            onTap: () => openEntityDossier(
                              context,
                              entityType: item.entityType,
                              entityId: item.entityId,
                              locale: locale,
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
