/// Selection and cursor management for the editor.
///
/// Tracks cursor position, text selection, and provides navigation
/// helpers (word-level, line-level, document-level movement).
library;

import 'package:characters/characters.dart';

import '../core/line_buffer.dart';
import '../core/models.dart';

/// Manages the cursor position and text selection within a [LineBuffer].
class SelectionManager {
  final LineBuffer _buffer;

  /// The current cursor position (caret).
  BufferPosition _cursor = BufferPosition.zero;

  /// The anchor of the selection (where shift-select started).
  /// When equal to [_cursor], there is no active selection.
  BufferPosition _anchor = BufferPosition.zero;

  /// The preferred column for vertical movement (up/down).
  /// Preserved across consecutive vertical moves.
  int? _preferredColumn;

  SelectionManager(this._buffer);

  // ---------------------------------------------------------------------------
  // Read API
  // ---------------------------------------------------------------------------

  /// The current cursor (caret) position.
  BufferPosition get cursor => _cursor;

  /// The selection anchor. Equal to [cursor] when no selection is active.
  BufferPosition get anchor => _anchor;

  /// The current selection range (normalized: start <= end).
  BufferRange get selection => BufferRange(_anchor, _cursor);

  /// Whether there is an active (non-collapsed) selection.
  bool get hasSelection => _anchor != _cursor;

  // ---------------------------------------------------------------------------
  // Cursor placement
  // ---------------------------------------------------------------------------

  /// Moves the cursor to [pos], collapsing any selection.
  void moveTo(BufferPosition pos) {
    _cursor = _buffer.clamp(pos);
    _anchor = _cursor;
    _preferredColumn = null;
  }

  /// Moves the cursor to [pos], extending the selection from the anchor.
  void selectTo(BufferPosition pos) {
    _cursor = _buffer.clamp(pos);
    _preferredColumn = null;
  }

  /// Sets both anchor and cursor explicitly (e.g., from mouse drag).
  void setSelection(BufferPosition anchor, BufferPosition cursor) {
    _anchor = _buffer.clamp(anchor);
    _cursor = _buffer.clamp(cursor);
    _preferredColumn = null;
  }

  /// Selects the entire document.
  void selectAll() {
    _anchor = BufferPosition.zero;
    _cursor = _buffer.endPosition;
    _preferredColumn = null;
  }

  /// Collapses the selection to the cursor position.
  void collapse() {
    _anchor = _cursor;
    _preferredColumn = null;
  }

  /// Collapses the selection to the start of the current selection.
  void collapseToStart() {
    final start = selection.start;
    _cursor = start;
    _anchor = start;
    _preferredColumn = null;
  }

  /// Collapses the selection to the end of the current selection.
  void collapseToEnd() {
    final end = selection.end;
    _cursor = end;
    _anchor = end;
    _preferredColumn = null;
  }

  // ---------------------------------------------------------------------------
  // Character movement
  // ---------------------------------------------------------------------------

  /// Moves the cursor one grapheme cluster to the left.
  void moveLeft({bool extend = false}) {
    _preferredColumn = null;
    BufferPosition next;
    if (_cursor.column > 0) {
      final line = _buffer.lineAt(_cursor.line);
      final before = line.substring(0, _cursor.column);
      final chars = before.characters;
      if (chars.isNotEmpty) {
        final withoutLast = chars.skipLast(1);
        next = BufferPosition(_cursor.line, withoutLast.string.length);
      } else {
        next = BufferPosition(_cursor.line, 0);
      }
    } else if (_cursor.line > 0) {
      // Wrap to end of previous line.
      final prevLine = _cursor.line - 1;
      next = BufferPosition(prevLine, _buffer.lineLength(prevLine));
    } else {
      next = _cursor;
    }
    _cursor = next;
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor one grapheme cluster to the right.
  void moveRight({bool extend = false}) {
    _preferredColumn = null;
    BufferPosition next;
    if (_cursor.column < _buffer.lineLength(_cursor.line)) {
      final line = _buffer.lineAt(_cursor.line);
      final after = line.substring(_cursor.column);
      final chars = after.characters;
      if (chars.isNotEmpty) {
        final first = chars.first;
        next = BufferPosition(_cursor.line, _cursor.column + first.length);
      } else {
        next = _cursor;
      }
    } else if (_cursor.line < _buffer.lineCount - 1) {
      // Wrap to start of next line.
      next = BufferPosition(_cursor.line + 1, 0);
    } else {
      next = _cursor;
    }
    _cursor = next;
    if (!extend) _anchor = _cursor;
  }

  // ---------------------------------------------------------------------------
  // Line movement
  // ---------------------------------------------------------------------------

  /// Moves the cursor up one line, preserving preferred column.
  void moveUp({bool extend = false}) {
    if (_cursor.line == 0) {
      _cursor = BufferPosition(0, 0);
      if (!extend) _anchor = _cursor;
      return;
    }
    _preferredColumn ??= _cursor.column;
    final newLine = _cursor.line - 1;
    final col = _preferredColumn!.clamp(0, _buffer.lineLength(newLine));
    _cursor = BufferPosition(newLine, col);
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor down one line, preserving preferred column.
  void moveDown({bool extend = false}) {
    if (_cursor.line >= _buffer.lineCount - 1) {
      _cursor = BufferPosition(_cursor.line, _buffer.lineLength(_cursor.line));
      if (!extend) _anchor = _cursor;
      return;
    }
    _preferredColumn ??= _cursor.column;
    final newLine = _cursor.line + 1;
    final col = _preferredColumn!.clamp(0, _buffer.lineLength(newLine));
    _cursor = BufferPosition(newLine, col);
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor to the start of the current line.
  ///
  /// Implements "smart Home": the first press jumps to the first
  /// non-whitespace character; pressing again jumps to column 0.
  void moveToLineStart({bool extend = false}) {
    _preferredColumn = null;
    final line = _buffer.lineAt(_cursor.line);
    final firstNonSpace = line.indexOf(RegExp(r'\S'));
    final smartCol = firstNonSpace == -1 ? 0 : firstNonSpace;
    final targetCol = _cursor.column == smartCol ? 0 : smartCol;
    _cursor = BufferPosition(_cursor.line, targetCol);
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor to the end of the current line.
  void moveToLineEnd({bool extend = false}) {
    _preferredColumn = null;
    _cursor = BufferPosition(_cursor.line, _buffer.lineLength(_cursor.line));
    if (!extend) _anchor = _cursor;
  }

  // ---------------------------------------------------------------------------
  // Word movement
  // ---------------------------------------------------------------------------

  /// Moves the cursor one word to the left.
  void moveWordLeft({bool extend = false}) {
    _preferredColumn = null;
    _cursor = _findWordBoundaryLeft(_cursor);
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor one word to the right.
  void moveWordRight({bool extend = false}) {
    _preferredColumn = null;
    _cursor = _findWordBoundaryRight(_cursor);
    if (!extend) _anchor = _cursor;
  }

  /// Selects the word at the given [position].
  void selectWordAt(BufferPosition position) {
    final clamped = _buffer.clamp(position);
    _anchor = _findWordBoundaryLeft(clamped);
    _cursor = _findWordBoundaryRight(clamped);
    _preferredColumn = null;
  }

  /// Selects the entire line at the given [lineIndex].
  void selectLine(int lineIndex) {
    final line = lineIndex.clamp(0, _buffer.lineCount - 1);
    _anchor = BufferPosition(line, 0);
    _cursor = BufferPosition(line, _buffer.lineLength(line));
    _preferredColumn = null;
  }

  // ---------------------------------------------------------------------------
  // Document movement
  // ---------------------------------------------------------------------------

  /// Moves the cursor to the start of the document.
  void moveToDocStart({bool extend = false}) {
    _preferredColumn = null;
    _cursor = BufferPosition.zero;
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor to the end of the document.
  void moveToDocEnd({bool extend = false}) {
    _preferredColumn = null;
    _cursor = _buffer.endPosition;
    if (!extend) _anchor = _cursor;
  }

  // ---------------------------------------------------------------------------
  // Page movement
  // ---------------------------------------------------------------------------

  /// Moves the cursor up by [pageLines] lines (Page Up).
  void pageUp({int pageLines = 30, bool extend = false}) {
    _preferredColumn ??= _cursor.column;
    final newLine = (_cursor.line - pageLines).clamp(0, _buffer.lineCount - 1);
    final col = _preferredColumn!.clamp(0, _buffer.lineLength(newLine));
    _cursor = BufferPosition(newLine, col);
    if (!extend) _anchor = _cursor;
  }

  /// Moves the cursor down by [pageLines] lines (Page Down).
  void pageDown({int pageLines = 30, bool extend = false}) {
    _preferredColumn ??= _cursor.column;
    final newLine = (_cursor.line + pageLines).clamp(0, _buffer.lineCount - 1);
    final col = _preferredColumn!.clamp(0, _buffer.lineLength(newLine));
    _cursor = BufferPosition(newLine, col);
    if (!extend) _anchor = _cursor;
  }

  // ---------------------------------------------------------------------------
  // Post-edit adjustment
  // ---------------------------------------------------------------------------

  /// Adjusts cursor/anchor after an edit to the buffer.
  ///
  /// Places the cursor at the end of the newly inserted text.
  void afterEdit(BufferChange change) {
    _cursor = change.newRange.end;
    _anchor = _cursor;
    _preferredColumn = null;
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  BufferPosition _findWordBoundaryLeft(BufferPosition pos) {
    if (pos.column == 0) {
      // Wrap to end of previous line.
      if (pos.line > 0) {
        return BufferPosition(pos.line - 1, _buffer.lineLength(pos.line - 1));
      }
      return pos;
    }
    final line = _buffer.lineAt(pos.line);
    int col = pos.column - 1;
    // Skip whitespace.
    while (col > 0 && _isWhitespace(line.codeUnitAt(col))) {
      col--;
    }
    // Skip word characters.
    while (col > 0 && _isWordChar(line.codeUnitAt(col - 1))) {
      col--;
    }
    return BufferPosition(pos.line, col);
  }

  BufferPosition _findWordBoundaryRight(BufferPosition pos) {
    final lineLen = _buffer.lineLength(pos.line);
    if (pos.column >= lineLen) {
      // Wrap to start of next line.
      if (pos.line < _buffer.lineCount - 1) {
        return BufferPosition(pos.line + 1, 0);
      }
      return pos;
    }
    final line = _buffer.lineAt(pos.line);
    int col = pos.column;
    // Skip word characters.
    while (col < lineLen && _isWordChar(line.codeUnitAt(col))) {
      col++;
    }
    // Skip whitespace.
    while (col < lineLen && _isWhitespace(line.codeUnitAt(col))) {
      col++;
    }
    return BufferPosition(pos.line, col);
  }

  static bool _isWordChar(int c) {
    return (c >= 0x30 && c <= 0x39) || // 0-9
        (c >= 0x41 && c <= 0x5A) || // A-Z
        (c >= 0x61 && c <= 0x7A) || // a-z
        c == 0x5F || // _
        c > 0x7F; // Non-ASCII (CJK, etc.)
  }

  static bool _isWhitespace(int c) => c == 0x20 || c == 0x09;
}
