import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';
import '../../localization/app_strings.dart';
import '../saved_controller.dart';

/// Local SQLite favorite toggle + bookmark with customizable tag & note.
class FavoriteBookmarkBar extends StatelessWidget {
  const FavoriteBookmarkBar({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.locale,
    this.compact = false,
    this.onDark = false,
  });

  final String entityType;
  final int entityId;
  final String locale;
  final bool compact;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(locale);
    final saved = context.watch<SavedController>();
    final isFav = saved.isFavorite(entityType, entityId);
    final bookmark = saved.bookmarkFor(entityType, entityId);

    if (compact) {
      final p = context.musnad;
      final baseIconColor = onDark ? MusnadColors.ivory : p.text;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () async {
              final added = await saved.toggleFavorite(entityType, entityId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      added ? s.savedToFavorites : s.removedFromFavorites,
                    ),
                    duration: const Duration(milliseconds: 1400),
                  ),
                );
              }
            },
            icon: Icon(
              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFav
                  ? (onDark ? MusnadColors.antiqueGoldSoft : p.accent)
                  : baseIconColor,
              size: 21,
            ),
            tooltip: isFav ? s.removeFromFavorites : s.addToFavorites,
          ),
          IconButton(
            onPressed: () => showBookmarkEditorSheet(
              context,
              entityType: entityType,
              entityId: entityId,
              locale: locale,
            ),
            icon: Icon(
              bookmark != null
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: bookmark != null
                  ? MusnadColors.antiqueGold
                  : baseIconColor,
              size: 21,
            ),
            tooltip: bookmark != null ? s.editBookmark : s.addBookmark,
          ),
        ],
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () async {
            final added = await saved.toggleFavorite(entityType, entityId);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    added ? s.savedToFavorites : s.removedFromFavorites,
                  ),
                  duration: const Duration(milliseconds: 1400),
                ),
              );
            }
          },
          style: OutlinedButton.styleFrom(
            backgroundColor: isFav
                ? MusnadColors.sabaeanRed.withValues(alpha: 0.08)
                : MusnadColors.surface,
            side: BorderSide(
              color: isFav ? MusnadColors.sabaeanRed : MusnadColors.border,
            ),
          ),
          icon: Icon(
            isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 18,
            color: isFav ? MusnadColors.sabaeanRed : MusnadColors.charcoal,
          ),
          label: Text(isFav ? s.favorites : s.addToFavorites),
        ),
        OutlinedButton.icon(
          onPressed: () => showBookmarkEditorSheet(
            context,
            entityType: entityType,
            entityId: entityId,
            locale: locale,
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: bookmark != null
                ? MusnadColors.antiqueGold.withValues(alpha: 0.14)
                : MusnadColors.surface,
            side: BorderSide(
              color: bookmark != null ? MusnadColors.antiqueGold : MusnadColors.border,
            ),
          ),
          icon: Icon(
            bookmark != null
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded,
            size: 18,
            color: bookmark != null ? MusnadColors.charcoal : MusnadColors.charcoal,
          ),
          label: Text(
            bookmark != null
                ? (bookmark.tag.isNotEmpty ? bookmark.tag : s.editBookmark)
                : s.addBookmark,
          ),
        ),
      ],
    );
  }
}

Future<void> showBookmarkEditorSheet(
  BuildContext context, {
  required String entityType,
  required int entityId,
  required String locale,
}) async {
  final saved = context.read<SavedController>();
  final existing = saved.bookmarkFor(entityType, entityId);
  final s = AppStrings(locale);
  final tagCtrl = TextEditingController(text: existing?.tag ?? '');
  final noteCtrl = TextEditingController(text: existing?.note ?? '');
  final suggestions = locale == 'en'
      ? const ['Research', 'To Read', 'Important', 'Reference']
      : const ['بحث', 'للقراءة', 'مهم', 'مرجع'];

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: MusnadColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: MusnadColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                existing != null ? s.editBookmark : s.addBookmark,
                style: MusnadTypography.heading(locale, size: 17.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tagCtrl,
                decoration: InputDecoration(
                  labelText: s.bookmarkTag,
                  hintText: s.pick('مثال: بحث، مأرب، نقوش...', 'e.g. Research, Saba, Epigraphy'),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: {
                  ...suggestions,
                  ...saved.tags,
                }.take(8).map((t) {
                  return ActionChip(
                    label: Text(t),
                    onPressed: () => tagCtrl.text = t,
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: s.bookmarkNote,
                  hintText: s.pick(
                    'أضف ملاحظة تُحفظ على جهازك دون إنترنت...',
                    'Add a local note stored offline on this device...',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (existing != null) ...[
                    TextButton.icon(
                      onPressed: () async {
                        await saved.removeBookmark(entityType, entityId);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: MusnadColors.danger,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(s.removeBookmark),
                    ),
                    const Spacer(),
                  ] else
                    const Spacer(),
                  OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(s.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      await saved.saveBookmark(
                        type: entityType,
                        id: entityId,
                        tag: tagCtrl.text,
                        note: noteCtrl.text,
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: Text(s.save),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  tagCtrl.dispose();
  noteCtrl.dispose();
}
