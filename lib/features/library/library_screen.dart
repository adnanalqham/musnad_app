import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/entities/book.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/entities/taxonomy_and_sources.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/widgets/book_jacket.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import 'book_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.embedded = true});
  final bool embedded;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _categorySlug;
  String? _availability;
  String? _language;
  String? _civSlug;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _activeFilterCount =>
      (_availability != null ? 1 : 0) +
      (_language != null ? 1 : 0) +
      (_civSlug != null ? 1 : 0);

  void _openFilterSheet(
    BuildContext context, {
    required String locale,
    required List<Civilization> civs,
  }) {
    final s = AppStrings(locale);
    showMusnadBottomSheet(
      context: context,
      builder: (ctx) {
        String? tempAvail = _availability;
        String? tempLang = _language;
        String? tempCiv = _civSlug;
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
                            s.pick('تصفية المكتبة', 'Filter Library'),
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
                              s.pick('حالة الإتاحة', 'Availability'),
                              style: MusnadTypography.caption(locale, size: 12.2, weight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: Text(s.all),
                                  selected: tempAvail == null,
                                  onSelected: (_) => setSheet(() => tempAvail = null),
                                ),
                                ...AppConstants.bookAvailabilityLabels.keys.map(
                                  (k) => ChoiceChip(
                                    label: Text(AppConstants.availabilityLabel(k, locale)),
                                    selected: tempAvail == k,
                                    onSelected: (_) => setSheet(
                                      () => tempAvail = tempAvail == k ? null : k,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.pick('اللغة', 'Language'),
                              style: MusnadTypography.caption(locale, size: 12.2, weight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                ChoiceChip(
                                  label: Text(s.all),
                                  selected: tempLang == null,
                                  onSelected: (_) => setSheet(() => tempLang = null),
                                ),
                                ChoiceChip(
                                  label: Text(s.pick('العربية', 'Arabic')),
                                  selected: tempLang == 'ar',
                                  onSelected: (_) => setSheet(
                                    () => tempLang = tempLang == 'ar' ? null : 'ar',
                                  ),
                                ),
                                ChoiceChip(
                                  label: Text(s.pick('الإنجليزية', 'English')),
                                  selected: tempLang == 'en',
                                  onSelected: (_) => setSheet(
                                    () => tempLang = tempLang == 'en' ? null : 'en',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.civilizations,
                              style: MusnadTypography.caption(locale, size: 12.2, weight: FontWeight.w700),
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
                                _availability = null;
                                _language = null;
                                _civSlug = null;
                              });
                              Navigator.of(ctx).pop();
                            },
                            child: Text(s.resetFilters),
                          ),
                          const Spacer(),
                          FilledButton(
                            onPressed: () {
                              setState(() {
                                _availability = tempAvail;
                                _language = tempLang;
                                _civSlug = tempCiv;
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
    final libRepo = context.read<LibraryRepository>();
    final heritageRepo = context.read<HeritageRepository>();

    final body = FutureBuilder<List<Object>>(
      future: Future.wait([
        libRepo.getBooks(
          query: _query,
          categorySlug: _categorySlug,
          availabilityType: _availability,
          language: _language,
          civilizationSlug: _civSlug,
        ),
        libRepo.getBookCategories(),
        heritageRepo.getCivilizations(locale: locale),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: MusnadColors.sabaeanRed),
          );
        }
        final books = snapshot.data![0] as List<Book>;
        final categories = snapshot.data![1] as List<Category>;
        final civs = snapshot.data![2] as List<Civilization>;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.sm,
            MusnadSpace.screenX,
            MusnadSpace.xl,
          ),
          children: [
            // Single sleek mobile row (replaces 3 dropdown boxes!)
            Row(
              children: [
                Expanded(
                  child: MusnadSearchField(
                    controller: _searchCtrl,
                    hintText: s.pick(
                      'ابحث بعنوان الكتاب أو المؤلف...',
                      'Search title or author...',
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
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Category pills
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
            const SizedBox(height: 18),

            if (books.isEmpty)
              EmptyStateView(
                locale: locale,
                icon: Icons.menu_book_outlined,
                title: s.noResults,
                message: s.tryDifferentFilter,
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: books.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 22,
                  crossAxisSpacing: 16,
                  childAspectRatio: 0.50,
                ),
                itemBuilder: (context, idx) {
                  final book = books[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(MusnadRadius.sm),
                    onTap: () => Navigator.of(context).push(
                      musnadPageRoute(BookDetailScreen(bookId: book.id)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BookJacket(book: book, locale: locale),
                        const SizedBox(height: 9),
                        Text(
                          book.availabilityLabel(locale),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MusnadTypography.caption(
                            locale,
                            size: 11,
                            color: MusnadColors.sabaeanRed,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          book.displayTitle(locale),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MusnadTypography.heading(
                            locale,
                            size: 13.6,
                            height: 1.28,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          book.authorsLabel(locale),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MusnadTypography.caption(locale, size: 11.4),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        );
      },
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(s.navLibrary)),
      body: body,
    );
  }
}
