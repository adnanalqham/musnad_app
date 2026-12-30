import 'package:flutter/material.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';

/// Clean native renderer for the verified semantic HTML stored in SQLite
/// (`<p>`, `<h2>`, `<h3>`, `<ul>`, `<ol>`, `<li>`, `<blockquote>`, `<strong>`, `<em>`).
/// Zero WebView, zero third-party HTML parser quirks, exact Arabic/English typography.
class EditorialHtmlView extends StatelessWidget {
  const EditorialHtmlView({
    super.key,
    required this.html,
    required this.locale,
    this.fontSize = 15.5,
  });

  final String? html;
  final String locale;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final source = (html ?? '').trim();
    if (source.isEmpty) return const SizedBox.shrink();

    final blocks = _parseBlocks(source);
    final p = context.musnad;
    final widgets = <Widget>[];

    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      if (i > 0) widgets.add(SizedBox(height: block.topGap));
      widgets.add(_buildBlock(block, p));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }

  Widget _buildBlock(_HtmlBlock block, MusnadPalette p) {
    final baseStyle = MusnadTypography.body(
      locale,
      size: fontSize,
      color: p.text,
      height: locale == 'ar' ? 1.88 : 1.72,
    );

    return switch (block.kind) {
      _BlockKind.h2 => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text.rich(
            _buildInlineSpans(
              block.content,
              MusnadTypography.heading(locale, size: 19, color: p.text, height: 1.35),
            ),
          ),
        ),
      _BlockKind.h3 => Text.rich(
          _buildInlineSpans(
            block.content,
            MusnadTypography.heading(locale, size: 17, color: p.text, height: 1.35),
          ),
        ),
      _BlockKind.blockquote => Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 12, 10),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: p.gold, width: 3),
            ),
          ),
          child: Text.rich(
            _buildInlineSpans(
              block.content,
              baseStyle.copyWith(color: p.textSecondary),
            ),
          ),
        ),
      _BlockKind.bulletList => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: block.items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 11),
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(_buildInlineSpans(item, baseStyle)),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      _BlockKind.paragraph => Text.rich(
          _buildInlineSpans(block.content, baseStyle),
        ),
    };
  }

  TextSpan _buildInlineSpans(String raw, TextStyle base) {
    final normalized = _decodeEntities(raw.replaceAll(RegExp(r'\s+'), ' ').trim());
    final spans = <InlineSpan>[];
    final tokenRx = RegExp(r'(<strong>|</strong>|<em>|</em>|<b>|</b>|<i>|</i>)', caseSensitive: false);
    var bold = false;
    var italic = false;
    var cursor = 0;

    for (final match in tokenRx.allMatches(normalized)) {
      if (match.start > cursor) {
        final chunk = _stripRemainingTags(normalized.substring(cursor, match.start));
        if (chunk.isNotEmpty) {
          spans.add(TextSpan(
            text: chunk,
            style: base.copyWith(
              fontWeight: bold ? FontWeight.w700 : base.fontWeight,
              fontStyle: italic ? FontStyle.italic : base.fontStyle,
            ),
          ));
        }
      }
      final tag = match.group(0)!.toLowerCase();
      if (tag == '<strong>' || tag == '<b>') {
        bold = true;
      } else if (tag == '</strong>' || tag == '</b>') {
        bold = false;
      } else if (tag == '<em>' || tag == '<i>') {
        italic = true;
      } else if (tag == '</em>' || tag == '</i>') {
        italic = false;
      }
      cursor = match.end;
    }

    if (cursor < normalized.length) {
      final tail = _stripRemainingTags(normalized.substring(cursor));
      if (tail.isNotEmpty) {
        spans.add(TextSpan(
          text: tail,
          style: base.copyWith(
            fontWeight: bold ? FontWeight.w700 : base.fontWeight,
            fontStyle: italic ? FontStyle.italic : base.fontStyle,
          ),
        ));
      }
    }

    return TextSpan(style: base, children: spans);
  }

  List<_HtmlBlock> _parseBlocks(String html) {
    final blocks = <_HtmlBlock>[];
    final blockRx = RegExp(
      r'<(h2|h3|p|ul|ol|blockquote)\b[^>]*>([\s\S]*?)</\1>',
      caseSensitive: false,
    );
    var lastEnd = 0;

    for (final m in blockRx.allMatches(html)) {
      if (m.start > lastEnd) {
        final stray = _stripRemainingTags(_decodeEntities(html.substring(lastEnd, m.start))).trim();
        if (stray.isNotEmpty) {
          blocks.add(_HtmlBlock(_BlockKind.paragraph, stray, const [], 12));
        }
      }
      final tag = m.group(1)!.toLowerCase();
      final inner = m.group(2) ?? '';
      switch (tag) {
        case 'h2':
          blocks.add(_HtmlBlock(_BlockKind.h2, inner, const [], 18));
        case 'h3':
          blocks.add(_HtmlBlock(_BlockKind.h3, inner, const [], 14));
        case 'blockquote':
          blocks.add(_HtmlBlock(_BlockKind.blockquote, inner, const [], 14));
        case 'ul':
        case 'ol':
          final liRx = RegExp(r'<li\b[^>]*>([\s\S]*?)</li>', caseSensitive: false);
          final items = liRx.allMatches(inner).map((li) => li.group(1) ?? '').toList();
          if (items.isNotEmpty) {
            blocks.add(_HtmlBlock(_BlockKind.bulletList, '', items, 12));
          }
        default:
          blocks.add(_HtmlBlock(_BlockKind.paragraph, inner, const [], 12));
      }
      lastEnd = m.end;
    }

    if (lastEnd < html.length) {
      final tail = _stripRemainingTags(_decodeEntities(html.substring(lastEnd))).trim();
      if (tail.isNotEmpty) {
        blocks.add(_HtmlBlock(_BlockKind.paragraph, tail, const [], 12));
      }
    }
    return blocks;
  }

  String _stripRemainingTags(String s) => s.replaceAll(RegExp(r'<[^>]+>'), '');

  String _decodeEntities(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&mdash;', '—')
        .replaceAll('&ndash;', '–')
        .replaceAll('&rsquo;', '’')
        .replaceAll('&lsquo;', '‘')
        .replaceAll('&rdquo;', '”')
        .replaceAll('&ldquo;', '“');
  }
}

enum _BlockKind { h2, h3, paragraph, bulletList, blockquote }

class _HtmlBlock {
  const _HtmlBlock(this.kind, this.content, this.items, this.topGap);
  final _BlockKind kind;
  final String content;
  final List<String> items;
  final double topGap;
}
