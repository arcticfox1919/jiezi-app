/// Preview theme — extends [MdoraTheme] with block-level preview styles.
///
/// Separates editor chrome (gutter, cursor) from preview styles
/// (heading sizes, code block backgrounds, quote bars).
/// Modelled after GitHub Markdown and flutter_markdown defaults.
library;

import 'package:flutter/painting.dart';

/// Token types for code syntax highlighting inside fenced code blocks.
enum CodeTokenType {
  /// Language keyword (`if`, `for`, `class`, `fn`, …).
  keyword,

  /// String literal (`"..."`, `'...'`).
  string,

  /// Numeric literal (`42`, `3.14`).
  number,

  /// Comment (`//`, `/* */`, `#`).
  comment,

  /// Punctuation / operator.
  punctuation,

  /// Type or class name.
  type,

  /// Function / method name.
  function,

  /// Attribute / annotation / decorator.
  attribute,

  /// Everything else — falls back to [MdoraPreviewTheme.codeBlockStyle].
  plain,
}

/// Per-heading-level decoration that [buildHeading] can apply
/// (e.g., a bottom border for H1/H2).
class HeadingDecoration {
  /// Padding around the heading content.
  final EdgeInsets padding;

  /// Optional bottom border (used by H1, H2 like GitHub style).
  final BoxBorder? border;

  const HeadingDecoration({this.padding = EdgeInsets.zero, this.border});
}

/// Visual configuration for the preview renderer.
class MdoraPreviewTheme {
  /// Text style for body / paragraph text.
  final TextStyle bodyStyle;

  /// Text styles for headings h1–h6.
  final List<TextStyle> headingStyles;

  /// Decorations (borders, extra padding) per heading level h1–h6.
  final List<HeadingDecoration> headingDecorations;

  /// Text style for inline code.
  final TextStyle inlineCodeStyle;

  /// Background + text style for fenced code blocks.
  final TextStyle codeBlockStyle;

  /// Background colour for code blocks.
  final Color codeBlockBackground;

  /// Border radius for code blocks.
  final double codeBlockRadius;

  /// Syntax-highlight token styles inside fenced code blocks.
  final Map<CodeTokenType, TextStyle> codeTokenStyles;

  /// Colour of the block-quote left bar.
  final Color quoteBarColor;

  /// Width of the block-quote left bar.
  final double quoteBarWidth;

  /// Text style for block-quote content.
  final TextStyle quoteStyle;

  /// Colour for thematic breaks (horizontal rules).
  final Color thematicBreakColor;

  /// Text style for table cells.
  final TextStyle tableStyle;

  /// Header row background colour for tables.
  final Color tableHeaderBackground;

  /// Border colour for tables.
  final Color tableBorderColor;

  /// Vertical spacing between blocks.
  final double blockSpacing;

  /// Horizontal padding around each block.
  final double horizontalPadding;

  const MdoraPreviewTheme({
    required this.bodyStyle,
    required this.headingStyles,
    this.headingDecorations = const [],
    required this.inlineCodeStyle,
    required this.codeBlockStyle,
    required this.codeBlockBackground,
    this.codeBlockRadius = 6,
    this.codeTokenStyles = const {},
    required this.quoteBarColor,
    this.quoteBarWidth = 3,
    required this.quoteStyle,
    required this.thematicBreakColor,
    required this.tableStyle,
    required this.tableHeaderBackground,
    required this.tableBorderColor,
    this.blockSpacing = 12,
    this.horizontalPadding = 16,
  });

  /// Creates a copy with the given fields replaced.
  MdoraPreviewTheme copyWith({
    TextStyle? bodyStyle,
    List<TextStyle>? headingStyles,
    List<HeadingDecoration>? headingDecorations,
    TextStyle? inlineCodeStyle,
    TextStyle? codeBlockStyle,
    Color? codeBlockBackground,
    double? codeBlockRadius,
    Map<CodeTokenType, TextStyle>? codeTokenStyles,
    Color? quoteBarColor,
    double? quoteBarWidth,
    TextStyle? quoteStyle,
    Color? thematicBreakColor,
    TextStyle? tableStyle,
    Color? tableHeaderBackground,
    Color? tableBorderColor,
    double? blockSpacing,
    double? horizontalPadding,
  }) {
    return MdoraPreviewTheme(
      bodyStyle: bodyStyle ?? this.bodyStyle,
      headingStyles: headingStyles ?? this.headingStyles,
      headingDecorations: headingDecorations ?? this.headingDecorations,
      inlineCodeStyle: inlineCodeStyle ?? this.inlineCodeStyle,
      codeBlockStyle: codeBlockStyle ?? this.codeBlockStyle,
      codeBlockBackground: codeBlockBackground ?? this.codeBlockBackground,
      codeBlockRadius: codeBlockRadius ?? this.codeBlockRadius,
      codeTokenStyles: codeTokenStyles ?? this.codeTokenStyles,
      quoteBarColor: quoteBarColor ?? this.quoteBarColor,
      quoteBarWidth: quoteBarWidth ?? this.quoteBarWidth,
      quoteStyle: quoteStyle ?? this.quoteStyle,
      thematicBreakColor: thematicBreakColor ?? this.thematicBreakColor,
      tableStyle: tableStyle ?? this.tableStyle,
      tableHeaderBackground:
          tableHeaderBackground ?? this.tableHeaderBackground,
      tableBorderColor: tableBorderColor ?? this.tableBorderColor,
      blockSpacing: blockSpacing ?? this.blockSpacing,
      horizontalPadding: horizontalPadding ?? this.horizontalPadding,
    );
  }

  /// Default dark preview theme (GitHub-style heading sizes + borders).
  factory MdoraPreviewTheme.dark() {
    const body = TextStyle(fontSize: 16, height: 1.6, color: Color(0xFFD4D4D4));
    const codeMono = TextStyle(
      fontFamily: 'JetBrains Mono',
      fontSize: 13,
      height: 1.5,
      color: Color(0xFFD4D4D4),
    );
    const borderColor = Color(0xFF444444);

    return MdoraPreviewTheme(
      bodyStyle: body,
      headingStyles: [
        // H1 — 2.25em, extra-bold
        body.copyWith(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          height: 1.25,
          letterSpacing: -0.5,
          color: const Color(0xFFE0E0E0),
        ),
        // H2 — 1.75em, bold
        body.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          height: 1.3,
          letterSpacing: -0.25,
          color: const Color(0xFFD8D8D8),
        ),
        // H3 — 1.375em, semi-bold
        body.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.35,
          color: const Color(0xFFD0D0D0),
        ),
        // H4 — 1.125em, semi-bold
        body.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          height: 1.4,
          color: const Color(0xFFC8C8C8),
        ),
        // H5 — 0.95em, medium
        body.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: const Color(0xFFB0B0B0),
        ),
        // H6 — 0.8em, medium, dimmest
        body.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF909090),
        ),
      ],
      headingDecorations: [
        // H1 — bottom border like GitHub
        HeadingDecoration(
          padding: const EdgeInsets.only(bottom: 8),
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        // H2 — thinner bottom border
        HeadingDecoration(
          padding: const EdgeInsets.only(bottom: 6),
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        // H3–H6 — no border
        const HeadingDecoration(),
        const HeadingDecoration(),
        const HeadingDecoration(),
        const HeadingDecoration(),
      ],
      inlineCodeStyle: body.copyWith(
        fontFamily: 'JetBrains Mono',
        fontSize: 13,
        color: const Color(0xFFCE9178),
        backgroundColor: const Color(0x20FFFFFF),
      ),
      codeBlockStyle: codeMono,
      codeBlockBackground: const Color(0xFF1E1E1E),
      codeTokenStyles: _darkCodeTokenStyles(codeMono),
      quoteBarColor: const Color(0xFF4EC9B0),
      quoteStyle: body.copyWith(
        color: const Color(0xFFA0A0A0),
        fontStyle: FontStyle.italic,
      ),
      thematicBreakColor: borderColor,
      tableStyle: body.copyWith(fontSize: 14),
      tableHeaderBackground: const Color(0xFF2D2D2D),
      tableBorderColor: borderColor,
    );
  }

  /// Default light preview theme (GitHub-style heading sizes + borders).
  factory MdoraPreviewTheme.light() {
    const body = TextStyle(fontSize: 16, height: 1.6, color: Color(0xFF24292F));
    const codeMono = TextStyle(
      fontFamily: 'JetBrains Mono',
      fontSize: 13,
      height: 1.5,
      color: Color(0xFF24292F),
    );
    const borderColor = Color(0xFFD0D7DE);

    return MdoraPreviewTheme(
      bodyStyle: body,
      headingStyles: [
        // H1
        body.copyWith(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          height: 1.25,
          letterSpacing: -0.5,
          color: const Color(0xFF1B1F24),
        ),
        // H2
        body.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          height: 1.3,
          letterSpacing: -0.25,
          color: const Color(0xFF1B1F24),
        ),
        // H3
        body.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          height: 1.35,
          color: const Color(0xFF24292F),
        ),
        // H4
        body.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          height: 1.4,
          color: const Color(0xFF24292F),
        ),
        // H5
        body.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF57606A),
        ),
        // H6
        body.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF6E7781),
        ),
      ],
      headingDecorations: [
        // H1
        HeadingDecoration(
          padding: const EdgeInsets.only(bottom: 8),
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        // H2
        HeadingDecoration(
          padding: const EdgeInsets.only(bottom: 6),
          border: Border(bottom: BorderSide(color: borderColor, width: 1)),
        ),
        const HeadingDecoration(),
        const HeadingDecoration(),
        const HeadingDecoration(),
        const HeadingDecoration(),
      ],
      inlineCodeStyle: body.copyWith(
        fontFamily: 'JetBrains Mono',
        fontSize: 13,
        color: const Color(0xFFA31515),
        backgroundColor: const Color(0x10000000),
      ),
      codeBlockStyle: codeMono,
      codeBlockBackground: const Color(0xFFF6F8FA),
      codeTokenStyles: _lightCodeTokenStyles(codeMono),
      quoteBarColor: const Color(0xFF008080),
      quoteStyle: body.copyWith(
        color: const Color(0xFF57606A),
        fontStyle: FontStyle.italic,
      ),
      thematicBreakColor: borderColor,
      tableStyle: body.copyWith(fontSize: 14),
      tableHeaderBackground: const Color(0xFFF0F0F0),
      tableBorderColor: const Color(0xFFDDDDDD),
    );
  }
}

// ---------------------------------------------------------------------------
// Code token styles — dark
// ---------------------------------------------------------------------------

Map<CodeTokenType, TextStyle> _darkCodeTokenStyles(TextStyle base) => {
  CodeTokenType.keyword: base.copyWith(color: const Color(0xFF569CD6)),
  CodeTokenType.string: base.copyWith(color: const Color(0xFFCE9178)),
  CodeTokenType.number: base.copyWith(color: const Color(0xFFB5CEA8)),
  CodeTokenType.comment: base.copyWith(
    color: const Color(0xFF6A9955),
    fontStyle: FontStyle.italic,
  ),
  CodeTokenType.punctuation: base.copyWith(color: const Color(0xFFD4D4D4)),
  CodeTokenType.type: base.copyWith(color: const Color(0xFF4EC9B0)),
  CodeTokenType.function: base.copyWith(color: const Color(0xFFDCDCAA)),
  CodeTokenType.attribute: base.copyWith(color: const Color(0xFF9CDCFE)),
  CodeTokenType.plain: base,
};

// ---------------------------------------------------------------------------
// Code token styles — light
// ---------------------------------------------------------------------------

Map<CodeTokenType, TextStyle> _lightCodeTokenStyles(TextStyle base) => {
  CodeTokenType.keyword: base.copyWith(color: const Color(0xFF0000FF)),
  CodeTokenType.string: base.copyWith(color: const Color(0xFFA31515)),
  CodeTokenType.number: base.copyWith(color: const Color(0xFF098658)),
  CodeTokenType.comment: base.copyWith(
    color: const Color(0xFF008000),
    fontStyle: FontStyle.italic,
  ),
  CodeTokenType.punctuation: base.copyWith(color: const Color(0xFF24292F)),
  CodeTokenType.type: base.copyWith(color: const Color(0xFF267F99)),
  CodeTokenType.function: base.copyWith(color: const Color(0xFF795E26)),
  CodeTokenType.attribute: base.copyWith(color: const Color(0xFF001080)),
  CodeTokenType.plain: base,
};
