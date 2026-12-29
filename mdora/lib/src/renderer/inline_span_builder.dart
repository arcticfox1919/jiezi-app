/// Builds inline [TextSpan] from a Markdown line for preview rendering.
///
/// Recognises bold, italic, inline code, strikethrough, links, images,
/// and WikiLinks. Used by the block builders to construct rich text.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/wiki_link_syntax.dart';
import 'preview_theme.dart';
import 'render_engine.dart';

/// Stateless inline span builder that converts Markdown text into rich
/// [InlineSpan] / [TextSpan] trees.
///
/// All methods are static — no instance state is needed.
class InlineSpanBuilder {
  const InlineSpanBuilder._();

  /// Converts a plain Markdown line into an [InlineSpan] list.
  ///
  /// [onLinkTap] fires for standard markdown links.
  /// [onWikiLinkTap] fires for WikiLinks `[[target]]`.
  static List<InlineSpan> build(
    String text,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final spans = <InlineSpan>[];
    int pos = 0;

    final wikiLinks = parseWikiLinks(text);
    int wikiIdx = 0;

    while (pos < text.length) {
      // Check for wiki link at this position.
      if (wikiIdx < wikiLinks.length && pos == wikiLinks[wikiIdx].startOffset) {
        final wl = wikiLinks[wikiIdx];
        final wikiRecognizer = onWikiLinkTap != null
            ? (TapGestureRecognizer()..onTap = () => onWikiLinkTap(wl.target))
            : null;
        if (wikiRecognizer != null) {
          MdoraRenderEngine.trackRecognizer(wikiRecognizer);
        }
        spans.add(
          TextSpan(
            text: wl.display,
            style: theme.bodyStyle.copyWith(
              color: const Color(0xFF4EC9B0),
              decoration: TextDecoration.underline,
            ),
            recognizer: wikiRecognizer,
          ),
        );
        pos = wl.endOffset;
        wikiIdx++;
        continue;
      }

      // Inline code: `...`
      if (text[pos] == '`') {
        final end = text.indexOf('`', pos + 1);
        if (end > pos) {
          spans.add(
            TextSpan(
              text: text.substring(pos + 1, end),
              style: theme.inlineCodeStyle,
            ),
          );
          pos = end + 1;
          continue;
        }
      }

      // Bold + italic: ***...***
      if (pos + 2 < text.length &&
          text[pos] == '*' &&
          text[pos + 1] == '*' &&
          text[pos + 2] == '*') {
        final end = text.indexOf('***', pos + 3);
        if (end > pos) {
          spans.add(
            TextSpan(
              text: text.substring(pos + 3, end),
              style: theme.bodyStyle.copyWith(
                fontWeight: FontWeight.bold,
                fontStyle: FontStyle.italic,
              ),
            ),
          );
          pos = end + 3;
          continue;
        }
      }

      // Bold: **...**
      if (pos + 1 < text.length && text[pos] == '*' && text[pos + 1] == '*') {
        final end = text.indexOf('**', pos + 2);
        if (end > pos) {
          spans.add(
            TextSpan(
              text: text.substring(pos + 2, end),
              style: theme.bodyStyle.copyWith(fontWeight: FontWeight.bold),
            ),
          );
          pos = end + 2;
          continue;
        }
      }

      // Italic: *...*
      if (text[pos] == '*') {
        final end = text.indexOf('*', pos + 1);
        if (end > pos) {
          spans.add(
            TextSpan(
              text: text.substring(pos + 1, end),
              style: theme.bodyStyle.copyWith(fontStyle: FontStyle.italic),
            ),
          );
          pos = end + 1;
          continue;
        }
      }

      // Strikethrough: ~~...~~
      if (pos + 1 < text.length && text[pos] == '~' && text[pos + 1] == '~') {
        final end = text.indexOf('~~', pos + 2);
        if (end > pos) {
          spans.add(
            TextSpan(
              text: text.substring(pos + 2, end),
              style: theme.bodyStyle.copyWith(
                decoration: TextDecoration.lineThrough,
              ),
            ),
          );
          pos = end + 2;
          continue;
        }
      }

      // Link: [text](url)
      if (text[pos] == '[') {
        final closeBracket = text.indexOf(']', pos + 1);
        if (closeBracket > pos &&
            closeBracket + 1 < text.length &&
            text[closeBracket + 1] == '(') {
          final closeParen = text.indexOf(')', closeBracket + 2);
          if (closeParen > closeBracket) {
            final linkText = text.substring(pos + 1, closeBracket);
            final url = text.substring(closeBracket + 2, closeParen);
            final linkRecognizer = onLinkTap != null
                ? (TapGestureRecognizer()..onTap = () => onLinkTap(url))
                : null;
            if (linkRecognizer != null) {
              MdoraRenderEngine.trackRecognizer(linkRecognizer);
            }
            spans.add(
              TextSpan(
                text: linkText,
                style: theme.bodyStyle.copyWith(
                  color: const Color(0xFF569CD6),
                  decoration: TextDecoration.underline,
                ),
                recognizer: linkRecognizer,
              ),
            );
            pos = closeParen + 1;
            continue;
          }
        }
      }

      // Image: ![alt](url)
      if (pos + 1 < text.length && text[pos] == '!' && text[pos + 1] == '[') {
        final closeBracket = text.indexOf(']', pos + 2);
        if (closeBracket > pos &&
            closeBracket + 1 < text.length &&
            text[closeBracket + 1] == '(') {
          final closeParen = text.indexOf(')', closeBracket + 2);
          if (closeParen > closeBracket) {
            final alt = text.substring(pos + 2, closeBracket);
            final url = text.substring(closeBracket + 2, closeParen);
            if (url.startsWith('http://') || url.startsWith('https://')) {
              spans.add(
                WidgetSpan(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      semanticLabel: alt,
                      errorBuilder: (_, __, ___) => Text(
                        '[$alt]',
                        style: theme.bodyStyle.copyWith(
                          color: const Color(0xFF569CD6),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            } else {
              spans.add(
                TextSpan(
                  text: '[$alt]',
                  style: theme.bodyStyle.copyWith(
                    color: const Color(0xFF569CD6),
                  ),
                ),
              );
            }
            pos = closeParen + 1;
            continue;
          }
        }
      }

      // Collect plain text run.
      final start = pos;
      while (pos < text.length &&
          text[pos] != '*' &&
          text[pos] != '`' &&
          text[pos] != '~' &&
          text[pos] != '[' &&
          text[pos] != '!' &&
          !(wikiIdx < wikiLinks.length &&
              pos == wikiLinks[wikiIdx].startOffset)) {
        pos++;
      }
      if (pos > start) {
        spans.add(
          TextSpan(text: text.substring(start, pos), style: theme.bodyStyle),
        );
      }

      // Safety: advance at least one char to avoid infinite loop.
      if (pos == start) {
        spans.add(
          TextSpan(text: text.substring(pos, pos + 1), style: theme.bodyStyle),
        );
        pos++;
      }
    }

    return spans;
  }

  /// Joins [lines] and builds a single [TextSpan] tree with inline
  /// formatting.
  static TextSpan buildTextSpan(
    List<String> lines,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final text = lines.join('\n');
    final spans = build(
      text,
      theme,
      onLinkTap: onLinkTap,
      onWikiLinkTap: onWikiLinkTap,
    );
    return TextSpan(children: spans);
  }
}
