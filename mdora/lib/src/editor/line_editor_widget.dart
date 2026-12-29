/// [LeafRenderObjectWidget] that wraps [RenderLineEditor].
///
/// Used as a child inside the editor's [SliverList] — one widget
/// per visible line. The parent is responsible for providing the
/// tokenised text and selection/cursor state for the line.
library;

import 'package:flutter/widgets.dart';

import '../core/line_tokenizer.dart';
import 'render_line_editor.dart';
import 'theme.dart';

/// Widget for a single editor line.
class LineEditorWidget extends LeafRenderObjectWidget {
  /// The text content of this line.
  final String text;

  /// The zero-based index of the line in the buffer.
  final int lineIndex;

  /// Tokens produced by [LineTokenizer] for syntax highlighting.
  final List<LineToken> tokens;

  /// The visual theme.
  final MdoraTheme theme;

  /// Selection column range on this line, or null if no selection overlaps.
  final ({int start, int end})? selectionRange;

  /// Column of the cursor on this line, or null if cursor is elsewhere.
  final int? cursorColumn;

  /// Whether this is the line the cursor is on.
  final bool isActiveLine;

  /// Find-match highlight ranges on this line (column offsets), or null.
  final List<({int start, int end})>? matchRanges;

  /// Column index of a bracket to highlight on this line, or null.
  final int? bracketHighlight;

  const LineEditorWidget({
    super.key,
    required this.text,
    required this.lineIndex,
    required this.tokens,
    required this.theme,
    this.selectionRange,
    this.cursorColumn,
    this.isActiveLine = false,
    this.matchRanges,
    this.bracketHighlight,
  });

  @override
  RenderLineEditor createRenderObject(BuildContext context) {
    return RenderLineEditor(
      text: text,
      lineIndex: lineIndex,
      tokens: tokens,
      theme: theme,
      selectionRange: selectionRange,
      cursorColumn: cursorColumn,
      isActiveLine: isActiveLine,
      matchRanges: matchRanges,
      bracketHighlight: bracketHighlight,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderLineEditor renderObject) {
    renderObject
      ..text = text
      ..lineIndex = lineIndex
      ..tokens = tokens
      ..theme = theme
      ..selectionRange = selectionRange
      ..cursorColumn = cursorColumn
      ..isActiveLine = isActiveLine
      ..matchRanges = matchRanges
      ..bracketHighlight = bracketHighlight;
  }
}
