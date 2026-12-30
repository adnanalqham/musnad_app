import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/entity_navigator.dart';
import '../../presentation/saved_controller.dart';
import '../../presentation/widgets/favorite_bookmark_bar.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';

/// Clean, quiet Saved items screen (no Settings button bloat, no empty tab counts).
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final saved = context.watch<SavedController>();
    final hasBookmarks = saved.bookmarks.isNotEmpty;

    final listContent = (_tab == 1 && hasBookmarks)
        ? ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              MusnadSpace.xs,
              MusnadSpace.screenX,
              MusnadSpace.xl,
            ),
            itemCount: saved.bookmarks.length,
            itemBuilder: (context, idx) {
              final bm = saved.bookmarks[idx];
              return MusnadListRow(
                locale: locale,
                kicker: bm.tag.isNotEmpty ? bm.tag : s.entityTypeLabel(bm.entityType),
                title: bm.localizedTitle(locale),
                subtitle: bm.note.isNotEmpty ? bm.note : null,
                leading: _SavedThumb(path: bm.thumbAssetPath),
                showDivider: idx < saved.bookmarks.length - 1,
                onTap: () => openEntityDossier(
                  context,
                  entityType: bm.entityType,
                  entityId: bm.entityId,
                  locale: locale,
                ),
                trailing: IconButton(
                  icon: Icon(Icons.edit_outlined, size: 19, color: p.textMuted),
                  onPressed: () => showBookmarkEditorSheet(
                    context,
                    entityType: bm.entityType,
                    entityId: bm.entityId,
                    locale: locale,
                  ),
                ),
              );
            },
          )
        : (saved.favorites.isEmpty
            ? EmptyStateView(
                locale: locale,
                icon: Icons.bookmark_border_rounded,
                title: s.emptySavedTitle,
                message: locale == 'en'
                    ? 'Tap the heart or bookmark icon on any site, kingdom, or article to keep it here.'
                    : 'اضغط على أيقونة الحفظ في أي موقع أو حضارة أو مقال للرجوع إليه هنا.',
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(
                  MusnadSpace.screenX,
                  MusnadSpace.xs,
                  MusnadSpace.screenX,
                  MusnadSpace.xl,
                ),
                itemCount: saved.favorites.length,
                itemBuilder: (context, idx) {
                  final fav = saved.favorites[idx];
                  return MusnadListRow(
                    locale: locale,
                    kicker: s.entityTypeLabel(fav.entityType),
                    title: fav.localizedTitle(locale),
                    leading: _SavedThumb(path: fav.thumbAssetPath),
                    showDivider: idx < saved.favorites.length - 1,
                    onTap: () => openEntityDossier(
                      context,
                      entityType: fav.entityType,
                      entityId: fav.entityId,
                      locale: locale,
                    ),
                    trailing: IconButton(
                      icon: Icon(
                        Icons.favorite_rounded,
                        color: p.accent,
                        size: 20,
                      ),
                      tooltip: s.removeFromFavorites,
                      onPressed: () => saved.toggleFavorite(
                        fav.entityType,
                        fav.entityId,
                      ),
                    ),
                  );
                },
              ));

    if (!hasBookmarks) return listContent;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.xs,
            MusnadSpace.screenX,
            MusnadSpace.xs,
          ),
          child: Row(
            children: [
              ChoiceChip(
                label: Text(s.favorites),
                selected: _tab == 0,
                onSelected: (_) => setState(() => _tab = 0),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(locale == 'en' ? 'Notes' : 'العلامات'),
                selected: _tab == 1,
                onSelected: (_) => setState(() => _tab = 1),
              ),
            ],
          ),
        ),
        Expanded(child: listContent),
      ],
    );
  }
}

class _SavedThumb extends StatelessWidget {
  const _SavedThumb({this.path});
  final String? path;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    if (path != null && path!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(MusnadRadius.sm),
        child: Container(
          width: 52,
          height: 52,
          color: p.plinth,
          child: Image.asset(path!, fit: BoxFit.contain),
        ),
      );
    }
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: p.surfaceSoft,
        borderRadius: BorderRadius.circular(MusnadRadius.sm),
      ),
      child: Icon(Icons.menu_book_outlined, color: p.accent, size: 20),
    );
  }
}
