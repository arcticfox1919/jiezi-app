/// Block widget builders for the Markdown preview renderer.
///
/// Each builder converts raw line content + [MdBlock] metadata into a
/// Flutter widget. All builders follow the [BlockWidgetBuilderFn]
/// signature from [MdoraRenderEngine].
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/models.dart';
import 'code_highlighter.dart';
import 'inline_span_builder.dart';
import 'preview_theme.dart';

/// Encapsulates all block widget builders as static methods.
///
/// Eliminates global functions — each builder follows the
/// [BlockWidgetBuilderFn] signature so it can be registered in
/// [MdoraRenderEngine].
class MdoraBlockBuilders {
  const MdoraBlockBuilders._();

  // -------------------------------------------------------------------------
  // Heading
  // -------------------------------------------------------------------------

  /// Builds a heading widget (h1–h6).
  ///
  /// Applies [HeadingDecoration] when available (bottom border for H1/H2).
  static Widget buildHeading(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final raw = lines.join('\n');
    final stripped = raw.replaceFirst(RegExp(r'^#{1,6}\s*'), '');

    final level = block.headingLevel.clamp(1, 6);
    final style = theme.headingStyles[level - 1];

    final topSpacing = theme.blockSpacing * (1.0 + (7 - level) * 0.3);

    final hasDecoration = theme.headingDecorations.length >= level;
    final decoration = hasDecoration
        ? theme.headingDecorations[level - 1]
        : null;

    Widget textWidget = Text.rich(
      TextSpan(
        children: InlineSpanBuilder.build(
          stripped,
          theme,
          onLinkTap: onLinkTap,
          onWikiLinkTap: onWikiLinkTap,
        ),
        style: style,
      ),
    );

    if (decoration != null && decoration.border != null) {
      textWidget = Container(
        padding: decoration.padding,
        decoration: BoxDecoration(border: decoration.border),
        child: textWidget,
      );
    }

    return Semantics(
      header: true,
      label: stripped,
      child: Padding(
        padding: EdgeInsets.only(
          left: theme.horizontalPadding,
          right: theme.horizontalPadding,
          top: topSpacing,
          bottom: theme.blockSpacing * 0.5,
        ),
        child: textWidget,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Paragraph
  // -------------------------------------------------------------------------

  /// Builds a paragraph widget.
  static Widget buildParagraph(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.horizontalPadding,
        vertical: theme.blockSpacing / 2,
      ),
      child: Text.rich(
        InlineSpanBuilder.buildTextSpan(
          lines,
          theme,
          onLinkTap: onLinkTap,
          onWikiLinkTap: onWikiLinkTap,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Code block
  // -------------------------------------------------------------------------

  /// Builds a fenced/indented code block with optional syntax highlighting.
  static Widget buildCodeBlock(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final contentLines = <String>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (i == 0 && RegExp(r'^(`{3,}|~{3,})').hasMatch(line)) continue;
      if (i == lines.length - 1 &&
          RegExp(r'^(`{3,}|~{3,})\s*$').hasMatch(line)) {
        continue;
      }
      contentLines.add(line);
    }
    final code = contentLines.join('\n');

    final hasTokenStyles = theme.codeTokenStyles.isNotEmpty;
    final language = block.codeLanguage;

    Widget codeWidget;
    if (hasTokenStyles && language != null && language.isNotEmpty) {
      codeWidget = Text.rich(
        TextSpan(
          children: CodeHighlighter.highlight(code, language, theme),
          style: theme.codeBlockStyle,
        ),
      );
    } else {
      codeWidget = Text(code, style: theme.codeBlockStyle);
    }

    Widget content = codeWidget;
    if (language != null && language.isNotEmpty) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                language,
                style: theme.codeBlockStyle.copyWith(
                  fontSize: 11,
                  color: theme.codeBlockStyle.color?.withValues(alpha: 0.5),
                ),
              ),
              _CodeBlockCopyButton(code: code, style: theme.codeBlockStyle),
            ],
          ),
          const SizedBox(height: 4),
          codeWidget,
        ],
      );
    } else {
      // No language tag — show copy button at top-right.
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: _CodeBlockCopyButton(
              code: code,
              style: theme.codeBlockStyle,
            ),
          ),
          codeWidget,
        ],
      );
    }

    return Semantics(
      image: true,
      label:
          'Code block${language != null && language.isNotEmpty ? ' ($language)' : ''}',
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: theme.horizontalPadding,
          vertical: theme.blockSpacing / 2,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.codeBlockBackground,
            borderRadius: BorderRadius.circular(theme.codeBlockRadius),
          ),
          child: content,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Unordered list
  // -------------------------------------------------------------------------

  /// Builds an unordered (bullet) list.
  static Widget buildUnorderedList(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final items = _parseListItems(lines, ordered: false);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.horizontalPadding,
        vertical: theme.blockSpacing / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items.map((item) {
          return Padding(
            padding: EdgeInsets.only(left: item.indent * 20.0, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: theme.bodyStyle.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    InlineSpanBuilder.buildTextSpan(
                      [item.text],
                      theme,
                      onLinkTap: onLinkTap,
                      onWikiLinkTap: onWikiLinkTap,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Ordered list
  // -------------------------------------------------------------------------

  /// Builds an ordered (numbered) list.
  static Widget buildOrderedList(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final items = _parseListItems(lines, ordered: true);
    int counter = 1;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.horizontalPadding,
        vertical: theme.blockSpacing / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items.map((item) {
          final num = counter++;
          return Padding(
            padding: EdgeInsets.only(left: item.indent * 20.0, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '$num.',
                    style: theme.bodyStyle,
                    textAlign: TextAlign.right,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    InlineSpanBuilder.buildTextSpan(
                      [item.text],
                      theme,
                      onLinkTap: onLinkTap,
                      onWikiLinkTap: onWikiLinkTap,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Block quote
  // -------------------------------------------------------------------------

  /// Builds a block quote with a left colour bar.
  static Widget buildBlockQuote(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final stripped = lines
        .map((l) => l.replaceFirst(RegExp(r'^>\s?'), ''))
        .toList();

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.horizontalPadding,
        vertical: theme.blockSpacing / 2,
      ),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: theme.quoteBarColor,
              width: theme.quoteBarWidth,
            ),
          ),
        ),
        padding: const EdgeInsets.only(left: 12),
        child: Text.rich(
          InlineSpanBuilder.buildTextSpan(
            stripped,
            theme,
            onLinkTap: onLinkTap,
            onWikiLinkTap: onWikiLinkTap,
          ),
          style: theme.quoteStyle,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Thematic break
  // -------------------------------------------------------------------------

  /// Builds a horizontal rule (thematic break).
  static Widget buildThematicBreak(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.horizontalPadding,
        vertical: theme.blockSpacing,
      ),
      child: Container(height: 1, color: theme.thematicBreakColor),
    );
  }

  // -------------------------------------------------------------------------
  // Table (GFM)
  // -------------------------------------------------------------------------

  /// Builds a GFM table.
  static Widget buildTable(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final rows = <List<String>>[];
    for (final line in lines) {
      if (RegExp(r'^\|?[\s\-:|]+\|?$').hasMatch(line)) continue;
      final cells = line
          .split('|')
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.isNotEmpty) rows.add(cells);
    }

    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    final colCount = rows.map((r) => r.length).reduce(math.max);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.horizontalPadding,
        vertical: theme.blockSpacing / 2,
      ),
      child: Table(
        border: TableBorder.all(color: theme.tableBorderColor, width: 1),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: rows.asMap().entries.map((entry) {
          final rowIdx = entry.key;
          final cells = entry.value;
          return TableRow(
            decoration: rowIdx == 0
                ? BoxDecoration(color: theme.tableHeaderBackground)
                : null,
            children: List.generate(colCount, (col) {
              final cellText = col < cells.length ? cells[col] : '';
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text.rich(
                  TextSpan(
                    children: InlineSpanBuilder.build(
                      cellText,
                      theme,
                      onLinkTap: onLinkTap,
                      onWikiLinkTap: onWikiLinkTap,
                    ),
                  ),
                  style: rowIdx == 0
                      ? theme.tableStyle.copyWith(fontWeight: FontWeight.bold)
                      : theme.tableStyle,
                ),
              );
            }),
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // List item parsing helper
  // -------------------------------------------------------------------------

  static List<_ListItem> _parseListItems(
    List<String> lines, {
    required bool ordered,
  }) {
    final items = <_ListItem>[];
    final pattern = ordered
        ? RegExp(r'^(\s*)\d+[.)]\s+(.*)')
        : RegExp(r'^(\s*)[-*+]\s+(.*)');
    String? currentText;
    int currentIndent = 0;

    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match != null) {
        if (currentText != null) {
          items.add(_ListItem(currentText, currentIndent));
        }
        currentIndent = match.group(1)!.length ~/ 2;
        currentText = match.group(2)!;
      } else if (currentText != null) {
        currentText = '$currentText ${line.trim()}';
      }
    }
    if (currentText != null) {
      items.add(_ListItem(currentText, currentIndent));
    }
    return items;
  }
}

// ---------------------------------------------------------------------------
// Private helpers
// ---------------------------------------------------------------------------

class _ListItem {
  final String text;
  final int indent;
  _ListItem(this.text, this.indent);
}

// ---------------------------------------------------------------------------
// Copy button for code blocks
// ---------------------------------------------------------------------------

/// A small copy button that copies code to the clipboard.
class _CodeBlockCopyButton extends StatefulWidget {
  final String code;
  final TextStyle style;

  const _CodeBlockCopyButton({required this.code, required this.style});

  @override
  State<_CodeBlockCopyButton> createState() => _CodeBlockCopyButtonState();
}

class _CodeBlockCopyButtonState extends State<_CodeBlockCopyButton> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _copy,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Text(
          _copied ? '✓' : '⧉',
          style: widget.style.copyWith(
            fontSize: 14,
            color: _copied
                ? const Color(0xFF4EC9B0)
                : widget.style.color?.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}
