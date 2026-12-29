/// Custom [RenderBox] for a single editor line.
///
/// Paints syntax-highlighted text using [TextPainter], handles
/// selection highlights, cursor, and line-number gutter. Performs
/// hit-testing so the parent widget can resolve tap positions to
/// buffer offsets.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../core/line_tokenizer.dart';
import '../core/models.dart';
import 'theme.dart';

/// The render object for a single editor line.
///
/// Created and updated by [LineEditorWidget]. Each visible line in
/// the [SliverList] gets its own [RenderLineEditor].
class RenderLineEditor extends RenderBox {
  // ----- fields set by the widget -----

  String _text;
  int _lineIndex;
  List<LineToken> _tokens;
  MdoraTheme _theme;

  /// The visible selection range on this line (column offsets), or null.
  ({int start, int end})? _selectionRange;

  /// Whether the cursor is on this line, and at which column.
  int? _cursorColumn;

  /// Whether this is the active (focused) line.
  bool _isActiveLine;

  /// Find-match highlight ranges on this line (column offsets), or null.
  List<({int start, int end})>? _matchRanges;

  // ----- cached layout -----

  TextPainter? _painter;
  String? _cachedText;
  List<LineToken>? _cachedTokens;

  RenderLineEditor({
    required String text,
    required int lineIndex,
    required List<LineToken> tokens,
    required MdoraTheme theme,
    ({int start, int end})? selectionRange,
    int? cursorColumn,
    bool isActiveLine = false,
    List<({int start, int end})>? matchRanges,
    int? bracketHighlight,
  }) : _text = text,
       _lineIndex = lineIndex,
       _tokens = tokens,
       _theme = theme,
       _selectionRange = selectionRange,
       _cursorColumn = cursorColumn,
       _isActiveLine = isActiveLine,
       _matchRanges = matchRanges,
       _bracketHighlight = bracketHighlight;

  // ---------------------------------------------------------------------------
  // Property setters (trigger relayout / repaint as needed)
  // ---------------------------------------------------------------------------

  set text(String value) {
    if (_text == value) return;
    _text = value;
    _invalidatePainter();
    markNeedsLayout();
  }

  set lineIndex(int value) {
    if (_lineIndex == value) return;
    _lineIndex = value;
    markNeedsPaint();
  }

  set tokens(List<LineToken> value) {
    if (identical(_tokens, value)) return;
    _tokens = value;
    _invalidatePainter();
    markNeedsLayout();
  }

  set theme(MdoraTheme value) {
    if (identical(_theme, value)) return;
    _theme = value;
    _invalidatePainter();
    markNeedsLayout();
  }

  set selectionRange(({int start, int end})? value) {
    if (_selectionRange == value) return;
    _selectionRange = value;
    markNeedsPaint();
  }

  set cursorColumn(int? value) {
    if (_cursorColumn == value) return;
    _cursorColumn = value;
    markNeedsPaint();
  }

  set isActiveLine(bool value) {
    if (_isActiveLine == value) return;
    _isActiveLine = value;
    markNeedsPaint();
  }

  set matchRanges(List<({int start, int end})>? value) {
    if (identical(_matchRanges, value)) return;
    _matchRanges = value;
    markNeedsPaint();
  }

  /// Column index of a bracket to highlight, or null.
  int? _bracketHighlight;

  set bracketHighlight(int? value) {
    if (_bracketHighlight == value) return;
    _bracketHighlight = value;
    markNeedsPaint();
  }

  // ---------------------------------------------------------------------------
  // TextPainter management
  // ---------------------------------------------------------------------------

  void _invalidatePainter() {
    _painter = null;
    _cachedText = null;
    _cachedTokens = null;
  }

  TextPainter _ensurePainter() {
    if (_painter != null && _cachedText == _text && _cachedTokens == _tokens) {
      return _painter!;
    }
    _painter = TextPainter(
      text: _buildTextSpan(),
      textDirection: TextDirection.ltr,
    );
    _cachedText = _text;
    _cachedTokens = _tokens;
    return _painter!;
  }

  TextSpan _buildTextSpan() {
    if (_tokens.isEmpty || _text.isEmpty) {
      return TextSpan(
        text: _text.isEmpty ? ' ' : _text,
        style: _theme.baseStyle,
      );
    }
    final children = <TextSpan>[];
    for (final token in _tokens) {
      final end = math.min(token.end, _text.length);
      final start = math.min(token.start, _text.length);
      if (start >= end) continue;
      children.add(
        TextSpan(
          text: _text.substring(start, end),
          style: _theme.styleFor(token.type),
        ),
      );
    }
    if (children.isEmpty) {
      return TextSpan(text: _text, style: _theme.baseStyle);
    }
    return TextSpan(children: children);
  }

  // ---------------------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------------------

  double get _textOffset => _theme.gutterWidth + _theme.gutterPadding;

  /// The text layout width derived from constraints.
  double get _textLayoutWidth {
    final w = constraints.maxWidth - _textOffset;
    return w > 0 ? w : double.infinity;
  }

  @override
  void performLayout() {
    final painter = _ensurePainter();
    painter.layout(maxWidth: _textLayoutWidth);
    size = Size(constraints.maxWidth, painter.height);
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final painter = _ensurePainter();
    final textWidth = width - _textOffset;
    painter.layout(maxWidth: textWidth > 0 ? textWidth : double.infinity);
    return painter.height;
  }

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double computeMinIntrinsicWidth(double height) {
    final painter = _ensurePainter();
    painter.layout(maxWidth: double.infinity);
    return painter.width + _textOffset;
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeMinIntrinsicWidth(height);

  // ---------------------------------------------------------------------------
  // Paint
  // ---------------------------------------------------------------------------

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final painter = _ensurePainter();
    painter.layout(maxWidth: _textLayoutWidth);

    final textX = offset.dx + _textOffset;
    final singleLineHeight = painter.preferredLineHeight;

    // Active line background — spans full rendered height.
    if (_isActiveLine && _theme.activeLineBackground != null) {
      canvas.drawRect(
        Rect.fromLTWH(offset.dx, offset.dy, size.width, size.height),
        Paint()..color = _theme.activeLineBackground!,
      );
    }

    // Gutter (line number) — vertically centred in the first visual line.
    _paintGutter(canvas, offset, singleLineHeight);

    // Match highlights (find results) — drawn below selection.
    if (_matchRanges != null && _matchRanges!.isNotEmpty) {
      _paintMatchRanges(canvas, painter, Offset(textX, offset.dy));
    }

    // Bracket highlight.
    if (_bracketHighlight != null) {
      _paintBracketHighlight(
        canvas,
        painter,
        Offset(textX, offset.dy),
        singleLineHeight,
      );
    }

    // Selection highlight.
    if (_selectionRange != null) {
      _paintSelection(canvas, painter, Offset(textX, offset.dy));
    }

    // Text.
    painter.paint(canvas, Offset(textX, offset.dy));

    // Cursor.
    if (_cursorColumn != null) {
      _paintCursor(canvas, painter, Offset(textX, offset.dy), singleLineHeight);
    }
  }

  void _paintGutter(Canvas canvas, Offset offset, double lineHeight) {
    final gutterPainter = TextPainter(
      text: TextSpan(text: '${_lineIndex + 1}', style: _theme.lineNumberStyle),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
    );
    gutterPainter.layout(
      minWidth: _theme.gutterWidth,
      maxWidth: _theme.gutterWidth,
    );
    // Vertically centre in the line height.
    final dy = offset.dy + (lineHeight - gutterPainter.height) / 2;
    gutterPainter.paint(canvas, Offset(offset.dx, dy));
    gutterPainter.dispose();
  }

  void _paintSelection(Canvas canvas, TextPainter painter, Offset textOffset) {
    final sel = _selectionRange!;
    final clampedStart = sel.start.clamp(0, _text.length);
    final clampedEnd = sel.end.clamp(0, _text.length);

    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: clampedStart, extentOffset: clampedEnd),
    );

    final paint = Paint()..color = _theme.selectionColor;
    for (final box in boxes) {
      canvas.drawRect(
        Rect.fromLTRB(
          textOffset.dx + box.left,
          textOffset.dy + box.top,
          textOffset.dx + box.right,
          textOffset.dy + box.bottom,
        ),
        paint,
      );
    }
  }

  void _paintBracketHighlight(
    Canvas canvas,
    TextPainter painter,
    Offset textOffset,
    double lineHeight,
  ) {
    final col = _bracketHighlight!.clamp(0, _text.length - 1);
    if (col < 0 || col >= _text.length) return;

    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: col, extentOffset: col + 1),
    );
    final borderPaint = Paint()
      ..color = const Color(0xFF808080)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final box in boxes) {
      canvas.drawRect(
        Rect.fromLTRB(
          textOffset.dx + box.left,
          textOffset.dy + box.top,
          textOffset.dx + box.right,
          textOffset.dy + box.bottom,
        ),
        borderPaint,
      );
    }
  }

  void _paintMatchRanges(
    Canvas canvas,
    TextPainter painter,
    Offset textOffset,
  ) {
    // Semi-transparent orange highlight for find matches.
    final paint = Paint()..color = const Color(0x40E8A838);
    final borderPaint = Paint()
      ..color = const Color(0xFFE8A838)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final range in _matchRanges!) {
      final start = range.start.clamp(0, _text.length);
      final end = range.end.clamp(0, _text.length);
      if (start >= end) continue;

      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      for (final box in boxes) {
        final rect = Rect.fromLTRB(
          textOffset.dx + box.left,
          textOffset.dy + box.top,
          textOffset.dx + box.right,
          textOffset.dy + box.bottom,
        );
        canvas.drawRect(rect, paint);
        canvas.drawRect(rect, borderPaint);
      }
    }
  }

  void _paintCursor(
    Canvas canvas,
    TextPainter painter,
    Offset textOffset,
    double lineHeight,
  ) {
    final col = _cursorColumn!.clamp(0, _text.length);
    final caretOffset = painter.getOffsetForCaret(
      TextPosition(offset: col),
      Rect.zero,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        textOffset.dx + caretOffset.dx,
        textOffset.dy + caretOffset.dy,
        _theme.cursorWidth,
        lineHeight,
      ),
      Paint()..color = _theme.cursorColor,
    );
  }

  // ---------------------------------------------------------------------------
  // Hit testing
  // ---------------------------------------------------------------------------

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hasSize) return false;
    return super.hitTest(result, position: position);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  /// Converts a local [position] into a column offset within this line.
  int getColumnForOffset(Offset position) {
    final painter = _ensurePainter();
    painter.layout(maxWidth: _textLayoutWidth);
    final localX = position.dx - _textOffset;
    final localY = position.dy;
    final textPos = painter.getPositionForOffset(Offset(localX, localY));
    return textPos.offset;
  }

  /// The zero-based line index in the buffer.
  int get lineIndex => _lineIndex;

  /// Returns the cursor rect at [column] in local coordinates.
  Rect cursorRect(int column) {
    final painter = _ensurePainter();
    painter.layout(maxWidth: _textLayoutWidth);
    final col = column.clamp(0, _text.length);
    final offset = painter.getOffsetForCaret(
      TextPosition(offset: col),
      Rect.zero,
    );
    return Rect.fromLTWH(
      _textOffset + offset.dx,
      offset.dy,
      _theme.cursorWidth,
      painter.preferredLineHeight,
    );
  }

  /// The [BufferPosition] (line + column) for a local tap [position].
  BufferPosition getBufferPosition(Offset position) {
    return BufferPosition(_lineIndex, getColumnForOffset(position));
  }

  @override
  void dispose() {
    _painter?.dispose();
    _painter = null;
    super.dispose();
  }
}
