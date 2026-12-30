import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/external_link_helper.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../presentation/widgets/book_jacket.dart';
import '../../presentation/widgets/citation_block.dart';
import '../../presentation/widgets/favorite_bookmark_bar.dart';
import '../../presentation/widgets/musnad_primitives.dart';
import '../../presentation/widgets/section_header.dart';
import '../civilizations/civilization_detail_screen.dart';

/// Clean Book Detail: jacket, title, author, summary, links, collapsible details.
class BookDetailScreen extends StatelessWidget {
  const BookDetailScreen({super.key, required this.bookId});
  final int bookId;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final repo = context.read<LibraryRepository>();

    return FutureBuilder<BookDetail?>(
      future: repo.getBookById(bookId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: CircularProgressIndicator(color: p.accent)),
          );
        }
        final detail = snapshot.data;
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyStateView(
              locale: locale,
              icon: Icons.error_outline,
              title: isEn ? 'Book not found' : 'الكتاب غير موجود',
            ),
          );
        }

        final book = detail.book;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              book.displayTitle(locale),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              FavoriteBookmarkBar(
                entityType: AppConstants.entityBook,
                entityId: book.id,
                locale: locale,
                compact: true,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              MusnadSpace.screenX,
              MusnadSpace.sm,
              MusnadSpace.screenX,
              MusnadSpace.xl,
            ),
            children: [
              Center(
                child: SizedBox(
                  width: 196,
                  child: BookJacket(book: book, locale: locale, large: true),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                book.displayTitle(locale),
                textAlign: TextAlign.center,
                style: MusnadTypography.display(locale, size: 22, color: p.text),
              ),
              if (book.authors.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  book.authorsLabel(locale),
                  textAlign: TextAlign.center,
                  style: MusnadTypography.caption(
                    locale,
                    size: 13.4,
                    color: p.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: 20),

              if (book.localizedSummary(locale) != null &&
                  book.localizedSummary(locale)!.isNotEmpty) ...[
                Text(
                  book.localizedSummary(locale)!,
                  style: MusnadTypography.body(
                    locale,
                    size: 14.8,
                    color: p.text,
                    height: 1.62,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (book.civilization != null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionChip(
                    label: Text(book.civilization!.localizedName(locale)),
                    onPressed: () => Navigator.of(context).push(
                      musnadPageRoute(
                        CivilizationDetailScreen(
                          civilizationId: book.civilization!.id,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (book.links.isNotEmpty) ...[
                ...book.links.asMap().entries.map((entry) {
                  final lk = entry.value;
                  return MusnadListRow(
                    locale: locale,
                    title: lk.localizedLabel(locale),
                    subtitle: lk.entityName,
                    showDivider: entry.key < book.links.length - 1,
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: p.accent,
                    ),
                    onTap: () => showExternalReferenceSheet(
                      context,
                      locale: locale,
                      title: lk.entityName,
                      url: lk.url,
                    ),
                  );
                }),
                const SizedBox(height: 14),
              ],

              // Collapsible bibliographic details (no data wall above the fold!)
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.hairline)),
                ),
                child: ExpansionTile(
                  title: Text(
                    isEn ? 'Book Details' : 'بيانات الكتاب',
                    style: MusnadTypography.heading(locale, size: 15, color: p.text),
                  ),
                  children: [
                    if (book.publisher != null)
                      MusnadSpecRow(
                        label: isEn ? 'Publisher' : 'الناشر',
                        value: book.publisher!.localizedName(locale),
                        locale: locale,
                      ),
                    if (book.displayYear(locale).isNotEmpty)
                      MusnadSpecRow(
                        label: isEn ? 'Year' : 'السنة',
                        value: book.displayYear(locale),
                        locale: locale,
                      ),
                    if (book.pages != null)
                      MusnadSpecRow(
                        label: isEn ? 'Pages' : 'الصفحات',
                        value: '${book.pages}',
                        locale: locale,
                      ),
                    if (book.isbn != null && book.isbn!.isNotEmpty)
                      MusnadSpecRow(
                        label: 'ISBN',
                        value: book.isbn!,
                        locale: locale,
                        ltrValue: true,
                        showDivider: false,
                      ),
                  ],
                ),
              ),

              CitationBlock(citations: detail.citations, locale: locale),
            ],
          ),
        );
      },
    );
  }
}
