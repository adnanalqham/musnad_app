import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/entities/historical_site.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/offline_yemen_atlas.dart';
import '../../presentation/widgets/section_header.dart';
import 'site_detail_screen.dart';

class SitesScreen extends StatefulWidget {
  const SitesScreen({
    super.key,
    this.embedded = false,
    this.initialAtlasMode = false,
  });

  final bool embedded;
  final bool initialAtlasMode;

  @override
  State<SitesScreen> createState() => _SitesScreenState();
}

class _SitesScreenState extends State<SitesScreen> {
  final _searchCtrl = TextEditingController();
  late bool _atlasMode = widget.initialAtlasMode;
  String _query = '';
  String? _siteType;
  String? _civSlug;
  String? _gov;
  HistoricalSite? _selectedPin;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _activeFilterCount =>
      (_siteType != null ? 1 : 0) +
      (_civSlug != null ? 1 : 0) +
      (_gov != null ? 1 : 0);

  void _openFilterSheet(
    BuildContext context, {
    required String locale,
    required List<Civilization> civs,
    required List<String> govs,
  }) {
    final s = AppStrings(locale);
    showMusnadBottomSheet(
      context: context,
      builder: (ctx) {
        String? tempType = _siteType;
        String? tempCiv = _civSlug;
        String? tempGov = _gov;
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.82,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        MusnadSpace.screenX,
                        MusnadSpace.md,
                        MusnadSpace.screenX,
                        MusnadSpace.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const MusnadSheetHandle(),
                          Text(
                            s.pick('تصفية المواقع الأثرية', 'Filter Sites'),
                            style: MusnadTypography.heading(locale, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          MusnadSpace.screenX,
                          MusnadSpace.md,
                          MusnadSpace.screenX,
                          MusnadSpace.md,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.pick('نوع الموقع', 'Site Type'),
                              style: MusnadTypography.caption(
                                locale,
                                size: 12.2,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: Text(s.all),
                                  selected: tempType == null,
                                  onSelected: (_) => setSheet(() => tempType = null),
                                ),
                                ...AppConstants.siteTypeLabels.keys
                                    .where((k) => k != 'rock_inscription')
                                    .map((k) => ChoiceChip(
                                          label: Text(AppConstants.siteTypeLabel(k, locale)),
                                          selected: tempType == k,
                                          onSelected: (_) => setSheet(
                                            () => tempType = tempType == k ? null : k,
                                          ),
                                        )),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.civilizations,
                              style: MusnadTypography.caption(
                                locale,
                                size: 12.2,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: Text(s.all),
                                  selected: tempCiv == null,
                                  onSelected: (_) => setSheet(() => tempCiv = null),
                                ),
                                ...civs.map((c) => ChoiceChip(
                                      label: Text(c.localizedName(locale)),
                                      selected: tempCiv == c.slug,
                                      onSelected: (_) => setSheet(
                                        () => tempCiv = tempCiv == c.slug ? null : c.slug,
                                      ),
                                    )),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.pick('المنطقة / المحافظة', 'Region / Governorate'),
                              style: MusnadTypography.caption(
                                locale,
                                size: 12.2,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: Text(s.all),
                                  selected: tempGov == null,
                                  onSelected: (_) => setSheet(() => tempGov = null),
                                ),
                                ...govs.map((g) => ChoiceChip(
                                      label: Text(g),
                                      selected: tempGov == g,
                                      onSelected: (_) => setSheet(
                                        () => tempGov = tempGov == g ? null : g,
                                      ),
                                    )),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        MusnadSpace.screenX,
                        MusnadSpace.sm,
                        MusnadSpace.screenX,
                        MusnadSpace.md,
                      ),
                      child: Row(
                        children: [
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _siteType = null;
                                _civSlug = null;
                                _gov = null;
                                _selectedPin = null;
                              });
                              Navigator.of(ctx).pop();
                            },
                            child: Text(s.resetFilters),
                          ),
                          const Spacer(),
                          FilledButton(
                            onPressed: () {
                              setState(() {
                                _siteType = tempType;
                                _civSlug = tempCiv;
                                _gov = tempGov;
                              });
                              Navigator.of(ctx).pop();
                            },
                            child: Text(s.pick('تطبيق', 'Apply')),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final repo = context.read<HeritageRepository>();

    final body = FutureBuilder<List<Object>>(
      future: Future.wait([
        repo.getSites(
          query: _query,
          siteType: _siteType,
          governorate: _gov,
          civilizationSlug: _civSlug,
          locale: locale,
        ),
        repo.getCivilizations(locale: locale),
        repo.getGovernorates(locale),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
          );
        }
        final sites = snapshot.data![0] as List<HistoricalSite>;
        final civs = snapshot.data![1] as List<Civilization>;
        final govs = snapshot.data![2] as List<String>;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.sm,
            MusnadSpace.screenX,
            MusnadSpace.xl,
          ),
          children: [
            // Single sleek mobile control row (replaces 2 dropdowns + segmented block!)
            Row(
              children: [
                Expanded(
                  child: MusnadSearchField(
                    controller: _searchCtrl,
                    hintText: s.pick(
                      'ابحث في المواقع أو المحافظات...',
                      'Search sites or regions...',
                    ),
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                MusnadFilterButton(
                  activeCount: _activeFilterCount,
                  tooltip: s.pick('تصفية', 'Filter'),
                  onPressed: () => _openFilterSheet(
                    context,
                    locale: locale,
                    civs: civs,
                    govs: govs,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: () => setState(() => _atlasMode = !_atlasMode),
                  tooltip: _atlasMode ? s.listView : s.atlasView,
                  style: IconButton.styleFrom(
                    backgroundColor: _atlasMode
                        ? MusnadColors.sabaeanRed
                        : MusnadColors.surface,
                    foregroundColor: _atlasMode
                        ? MusnadColors.ivory
                        : MusnadColors.charcoal,
                    minimumSize: const Size(MusnadSpace.minTouch, MusnadSpace.minTouch),
                    side: BorderSide(
                      color: _atlasMode
                          ? MusnadColors.sabaeanRed
                          : MusnadColors.borderHairline,
                    ),
                    shape: const CircleBorder(),
                  ),
                  icon: Icon(
                    _atlasMode ? Icons.view_agenda_outlined : Icons.map_outlined,
                    size: 20,
                  ),
                ),
              ],
            ),

            // Active filter summary pills (shown only when filtered!)
            if (_activeFilterCount > 0) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (_siteType != null)
                    InputChip(
                      label: Text(AppConstants.siteTypeLabel(_siteType!, locale)),
                      onDeleted: () => setState(() => _siteType = null),
                    ),
                  if (_civSlug != null)
                    InputChip(
                      label: Text(
                        civs
                                .where((c) => c.slug == _civSlug)
                                .firstOrNull
                                ?.localizedName(locale) ??
                            _civSlug!,
                      ),
                      onDeleted: () => setState(() => _civSlug = null),
                    ),
                  if (_gov != null)
                    InputChip(
                      label: Text(_gov!),
                      onDeleted: () => setState(() => _gov = null),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),

            if (_atlasMode) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(MusnadRadius.lg),
                child: OfflineYemenAtlas(
                  sites: sites,
                  locale: locale,
                  height: 310,
                  selectedSite: _selectedPin,
                  onSiteSelected: (site) => setState(() => _selectedPin = site),
                ),
              ),
              const SizedBox(height: 14),
              if (_selectedPin != null && sites.any((x) => x.id == _selectedPin!.id)) ...[
                _SiteRow(site: _selectedPin!, locale: locale, showDivider: true),
                const SizedBox(height: 8),
              ],
              Text(
                s.pick('الدليل (${sites.length})', 'Directory (${sites.length})'),
                style: MusnadTypography.heading(locale, size: 15),
              ),
              const SizedBox(height: 4),
            ],

            if (sites.isEmpty)
              EmptyStateView(
                locale: locale,
                icon: Icons.location_off_outlined,
                title: s.noResults,
                message: s.tryDifferentFilter,
              )
            else
              ...List.generate(sites.length, (i) {
                return _SiteRow(
                  site: sites[i],
                  locale: locale,
                  showDivider: i < sites.length - 1,
                );
              }),
          ],
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(_atlasMode ? s.mapAtlas : s.sites)),
      body: body,
    );
  }
}

class _SiteRow extends StatelessWidget {
  const _SiteRow({
    required this.site,
    required this.locale,
    required this.showDivider,
  });

  final HistoricalSite site;
  final String locale;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final tr = site.translation(locale);
    return MusnadListRow(
      locale: locale,
      kicker: '${site.siteTypeLabel(locale)} · ${site.localizedGovernorate(locale)}',
      title: tr?.name ?? site.slug,
      subtitle: tr?.excerpt,
      showDivider: showDivider,
      verticalPadding: 14,
      leading: SizedBox(
        width: 96,
        child: MediaPlate(
          media: site.heroMedia,
          locale: locale,
          aspectRatio: 4 / 3,
          useThumbnail: true,
          borderRadius: MusnadRadius.md,
        ),
      ),
      onTap: () => Navigator.of(context).push(
        musnadPageRoute(SiteDetailScreen(siteId: site.id)),
      ),
    );
  }
}
