/// Theme configuration for the mdora editor.
///
/// Defines text styles for all [TokenType] variants, cursor colour,
/// selection highlight, gutters, and spacing.
library;

import 'package:flutter/painting.dart';

import '../core/line_tokenizer.dart';

/// Visual theme for the editor surface.
class MdoraTheme {
  /// Base text style applied to all lines (font family, size, height).
  final TextStyle baseStyle;

  /// Per-token-type style overrides (merged on top of [baseStyle]).
  final Map<TokenType, TextStyle> tokenStyles;

  /// Cursor colour.
  final Color cursorColor;

  /// Cursor width in logical pixels.
  final double cursorWidth;

  /// Selection highlight colour.
  final Color selectionColor;

  /// Line number text style (gutter).
  final TextStyle lineNumberStyle;

  /// Width reserved for the gutter (including padding).
  final double gutterWidth;

  /// Padding between gutter and text.
  final double gutterPadding;

  /// Background colour for the current (active) line.
  final Color? activeLineBackground;

  const MdoraTheme({
    required this.baseStyle,
    this.tokenStyles = const {},
    this.cursorColor = const Color(0xFF000000),
    this.cursorWidth = 2.0,
    this.selectionColor = const Color(0x40448AFF),
    this.lineNumberStyle = const TextStyle(
      color: Color(0xFF999999),
      fontSize: 13,
    ),
    this.gutterWidth = 48,
    this.gutterPadding = 12,
    this.activeLineBackground,
  });

  /// A sensible default dark theme.
  factory MdoraTheme.dark() {
    const base = TextStyle(
      fontFamily: 'JetBrains Mono',
      fontSize: 14,
      height: 1.5,
      color: Color(0xFFD4D4D4),
    );
    return MdoraTheme(
      baseStyle: base,
      cursorColor: const Color(0xFFAEAFAD),
      selectionColor: const Color(0x40264F78),
      activeLineBackground: const Color(0x15FFFFFF),
      lineNumberStyle: base.copyWith(
        color: const Color(0xFF858585),
        fontSize: 13,
      ),
      tokenStyles: {
        TokenType.bold: const TextStyle(fontWeight: FontWeight.bold),
        TokenType.italic: const TextStyle(fontStyle: FontStyle.italic),
        TokenType.boldItalic: const TextStyle(
          fontWeight: FontWeight.bold,
          fontStyle: FontStyle.italic,
        ),
        TokenType.inlineCode: const TextStyle(
          fontFamily: 'JetBrains Mono',
          color: Color(0xFFCE9178),
          backgroundColor: Color(0x20FFFFFF),
        ),
        TokenType.strikethrough: const TextStyle(
          decoration: TextDecoration.lineThrough,
        ),
        TokenType.link: const TextStyle(
          color: Color(0xFF569CD6),
          decoration: TextDecoration.underline,
        ),
        TokenType.image: const TextStyle(color: Color(0xFF569CD6)),
        TokenType.wikiLink: const TextStyle(
          color: Color(0xFF4EC9B0),
          decoration: TextDecoration.underline,
        ),
        TokenType.headingMarker: const TextStyle(
          color: Color(0xFF569CD6),
          fontWeight: FontWeight.bold,
        ),
        TokenType.listMarker: const TextStyle(color: Color(0xFFD7BA7D)),
        TokenType.quoteMarker: const TextStyle(color: Color(0xFF6A9955)),
        TokenType.codeFence: const TextStyle(color: Color(0xFF808080)),
        TokenType.horizontalRule: const TextStyle(color: Color(0xFF808080)),
        TokenType.htmlTag: const TextStyle(color: Color(0xFF808080)),
        TokenType.escape: const TextStyle(color: Color(0xFFD7BA7D)),
      },
    );
  }

  /// A sensible default light theme.
  factory MdoraTheme.light() {
    const base = TextStyle(
      fontFamily: 'JetBrains Mono',
      fontSize: 14,
      height: 1.5,
      color: Color(0xFF1E1E1E),
    );
    return MdoraTheme(
      baseStyle: base,
      cursorColor: const Color(0xFF000000),
      selectionColor: const Color(0x40ADD6FF),
      activeLineBackground: const Color(0x08000000),
      lineNumberStyle: base.copyWith(
        color: const Color(0xFF999999),
        fontSize: 13,
      ),
      tokenStyles: {
        TokenType.bold: const TextStyle(fontWeight: FontWeight.bold),
        TokenType.italic: const TextStyle(fontStyle: FontStyle.italic),
        TokenType.boldItalic: const TextStyle(
          fontWeight: FontWeight.bold,
          fontStyle: FontStyle.italic,
        ),
        TokenType.inlineCode: const TextStyle(
          fontFamily: 'JetBrains Mono',
          color: Color(0xFFA31515),
          backgroundColor: Color(0x10000000),
        ),
        TokenType.strikethrough: const TextStyle(
          decoration: TextDecoration.lineThrough,
        ),
        TokenType.link: const TextStyle(
          color: Color(0xFF0000FF),
          decoration: TextDecoration.underline,
        ),
        TokenType.image: const TextStyle(color: Color(0xFF0000FF)),
        TokenType.wikiLink: const TextStyle(
          color: Color(0xFF008080),
          decoration: TextDecoration.underline,
        ),
        TokenType.headingMarker: const TextStyle(
          color: Color(0xFF0000FF),
          fontWeight: FontWeight.bold,
        ),
        TokenType.listMarker: const TextStyle(color: Color(0xFF795E26)),
        TokenType.quoteMarker: const TextStyle(color: Color(0xFF008000)),
        TokenType.codeFence: const TextStyle(color: Color(0xFF808080)),
        TokenType.horizontalRule: const TextStyle(color: Color(0xFF808080)),
        TokenType.htmlTag: const TextStyle(color: Color(0xFF808080)),
        TokenType.escape: const TextStyle(color: Color(0xFF795E26)),
      },
    );
  }

  /// Resolves the effective [TextStyle] for a given [TokenType].
  TextStyle styleFor(TokenType type) {
    final override = tokenStyles[type];
    if (override == null) return baseStyle;
    return baseStyle.merge(override);
  }
}
