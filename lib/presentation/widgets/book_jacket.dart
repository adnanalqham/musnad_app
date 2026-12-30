import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';
import '../../domain/entities/book.dart';

/// Clothbound monograph jacket matching Laravel components/book-jacket.blade.php.
class BookJacket extends StatelessWidget {
  const BookJacket({
    super.key,
    required this.book,
    required this.locale,
    this.large = false,
  });

  final Book book;
  final String locale;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final tone = MusnadColors.bookJacketTone(book.category?.slug);
    final title = book.displayTitle(locale);
    final authors = book.authorsLabel(locale);
    final categoryName = book.category?.localizedName(locale) ??
        (locale == 'en' ? 'Reference' : 'مرجع');
    final year = book.displayYear(locale);
    final publisher = book.publisher?.localizedName(locale) ??
        (locale == 'en' ? 'MUSNAD Index' : 'فهرس مُسند');
    final isRtl = locale == 'ar';

    return AspectRatio(
      aspectRatio: 3 / 4,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite ? constraints.maxWidth : (large ? 210.0 : 150.0);
          final isCompact = w < 170;
          final titleSize = large ? (w * 0.088).clamp(15.5, 21.0) : (w * 0.086).clamp(11.5, 13.8);
          final authorSize = large ? (w * 0.056).clamp(11.0, 13.0) : (w * 0.066).clamp(9.8, 10.8);
          final metaSize = large ? (w * 0.052).clamp(10.5, 12.0) : (w * 0.062).clamp(9.2, 10.4);
          final innerPad = large ? (w * 0.072).clamp(12.0, 18.0) : (w * 0.068).clamp(8.0, 11.0);
          final outerStart = large ? 22.0 : 18.0;
          final outerOther = large ? 16.0 : 12.0;

          return Container(
            decoration: BoxDecoration(
              color: tone.bg,
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(
                  color: MusnadColors.charcoal.withValues(alpha: 0.14),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // Subtle book spine crease
                PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  start: 0,
                  width: large ? 14 : 11,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: isRtl ? Alignment.centerRight : Alignment.centerLeft,
                        end: isRtl ? Alignment.centerLeft : Alignment.centerRight,
                        colors: [
                          Colors.black.withValues(alpha: 0.34),
                          Colors.white.withValues(alpha: 0.09),
                          Colors.black.withValues(alpha: 0.18),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Inner blind-rule editorial frame
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    outerStart,
                    outerOther,
                    outerOther,
                    outerOther,
                  ),
                  child: Container(
                    padding: EdgeInsets.all(innerPad),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: tone.rule.withValues(alpha: 0.38),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                categoryName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: MusnadTypography.uiFamily(locale),
                                  fontSize: metaSize,
                                  fontWeight: FontWeight.w500,
                                  color: tone.rule,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '\u{10A63}',
                              style: MusnadTypography.musnad(
                                size: large ? 14 : 12,
                                color: tone.rule.withValues(alpha: 0.85),
                                letterSpacing: 0,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isCompact ? 5 : 7),
                        Container(
                          width: large ? 32 : 22,
                          height: 1,
                          color: tone.rule.withValues(alpha: 0.65),
                        ),
                        const Spacer(),
                        Flexible(
                          flex: 6,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  maxLines: isCompact ? 3 : 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: MusnadTypography.display(
                                    locale,
                                    size: titleSize,
                                    color: tone.text,
                                    height: 1.24,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (authors.isNotEmpty) ...[
                                SizedBox(height: isCompact ? 4 : 6),
                                Text(
                                  authors,
                                  maxLines: isCompact ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: MusnadTypography.uiFamily(locale),
                                    fontSize: authorSize,
                                    color: tone.muted,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: EdgeInsets.only(top: isCompact ? 5 : 7),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: tone.rule.withValues(alpha: 0.28),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  publisher,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: MusnadTypography.uiFamily(locale),
                                    fontSize: metaSize,
                                    color: tone.muted,
                                  ),
                                ),
                              ),
                              if (year.isNotEmpty) ...[
                                const SizedBox(width: 4),
                                Directionality(
                                  textDirection: AppConstants.containsArabic(year)
                                      ? TextDirection.rtl
                                      : TextDirection.ltr,
                                  child: Text(
                                    year,
                                    style: TextStyle(
                                      fontFamily: MusnadTypography.uiFamily(locale),
                                      fontSize: metaSize,
                                      fontWeight: FontWeight.w600,
                                      color: tone.rule,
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
              ],
            ),
          );
        },
      ),
    );
  }
}
