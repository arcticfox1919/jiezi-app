/// The central editor controller tying all subsystems together.
///
/// [MdoraEditorController] owns the [LineBuffer] and coordinates
/// [SelectionManager], [UndoRedoManager], [BlockParser], and
/// [LineTokenizer]. Widget layers listen to it via [ChangeNotifier].
library;

import 'package:characters/characters.dart';
import 'package:flutter/foundation.dart';

import '../core/block_parser.dart';
import '../core/line_buffer.dart';
import '../core/line_tokenizer.dart';
import '../core/models.dart';
import 'selection_manager.dart';
import 'undo_redo_manager.dart';

/// Controller for the mdora Markdown editor.
///
/// Exposes a public API for text manipulation, selection, undo/redo,
/// and block/token state. Notifies listeners on every mutation.
class MdoraEditorController extends ChangeNotifier {
  /// The underlying line buffer.
  final LineBuffer buffer;

  /// Selection and cursor management.
  late final SelectionManager selection;

  /// Undo/redo stack.
  late final UndoRedoManager undoRedo;

  /// Incremental block parser.
  final BlockParser _blockParser = BlockParser();

  /// Line-level tokenizer.
  final LineTokenizer _tokenizer = LineTokenizer();

  /// Parsed blocks (updated after every edit).
  List<MdBlock> _blocks = [];

  /// The current list of parsed blocks.
  List<MdBlock> get blocks => _blocks;

  /// Whether the document has been modified since the last [markClean].
  bool _dirty = false;
  bool get isDirty => _dirty;

  /// Creates a controller with the given initial [text].
  MdoraEditorController({String text = ''})
    : buffer = LineBuffer.fromText(text) {
    selection = SelectionManager(buffer);
    undoRedo = UndoRedoManager(buffer);
    _blocks = _blockParser.parse(buffer);
  }

  /// Creates a controller from an existing [LineBuffer].
  MdoraEditorController.fromBuffer(this.buffer) {
    selection = SelectionManager(buffer);
    undoRedo = UndoRedoManager(buffer);
    _blocks = _blockParser.parse(buffer);
  }

  // ---------------------------------------------------------------------------
  // Read API
  // ---------------------------------------------------------------------------

  /// The full text content of the editor.
  String get text => buffer.text;

  /// The number of lines in the document.
  int get lineCount => buffer.lineCount;

  /// Returns the content of line [index].
  String lineAt(int index) => buffer.lineAt(index);

  /// Returns the tokenizer for external use (e.g., by the renderer).
  LineTokenizer get tokenizer => _tokenizer;

  // ---------------------------------------------------------------------------
  // Edit API
  // ---------------------------------------------------------------------------

  /// Replaces the selected text (or inserts at cursor if no selection)
  /// with [text].
  void insertText(String text) {
    final range = selection.selection;
    final removedText = buffer.textInRange(range);

    buffer.replaceRange(range, text);

    // Compute the new end position.
    final lines = text.split('\n');
    final BufferPosition newEnd;
    if (lines.length == 1) {
      newEnd = BufferPosition(
        range.start.line,
        range.start.column + text.length,
      );
    } else {
      newEnd = BufferPosition(
        range.start.line + lines.length - 1,
        lines.last.length,
      );
    }

    final change = BufferChange(
      oldRange: range,
      newRange: BufferRange(range.start, newEnd),
    );

    undoRedo.record(
      EditOperation(
        oldRange: range,
        removedText: removedText,
        newRange: BufferRange(range.start, newEnd),
        insertedText: text,
      ),
    );

    selection.afterEdit(change);
    _updateBlocks(change);
    _dirty = true;
    notifyListeners();
  }

  /// Deletes the grapheme cluster before the cursor (Backspace).
  void deleteBack() {
    if (selection.hasSelection) {
      _deleteSelection();
      return;
    }
    final pos = selection.cursor;
    if (pos == BufferPosition.zero) return;

    BufferPosition deleteStart;
    if (pos.column > 0) {
      deleteStart = _prevGraphemeBoundary(pos);
    } else {
      // Merge with previous line.
      deleteStart = BufferPosition(
        pos.line - 1,
        buffer.lineLength(pos.line - 1),
      );
    }

    final range = BufferRange(deleteStart, pos);
    _deleteRange(range);
  }

  /// Deletes the grapheme cluster after the cursor (Delete key).
  void deleteForward() {
    if (selection.hasSelection) {
      _deleteSelection();
      return;
    }
    final pos = selection.cursor;
    if (pos == buffer.endPosition) return;

    BufferPosition deleteEnd;
    if (pos.column < buffer.lineLength(pos.line)) {
      deleteEnd = _nextGraphemeBoundary(pos);
    } else {
      // Merge with next line.
      deleteEnd = BufferPosition(pos.line + 1, 0);
    }

    final range = BufferRange(pos, deleteEnd);
    _deleteRange(range);
  }

  /// Returns the position one grapheme cluster before [pos] on the same line.
  BufferPosition _prevGraphemeBoundary(BufferPosition pos) {
    final line = buffer.lineAt(pos.line);
    final before = line.substring(0, pos.column);
    final chars = before.characters;
    if (chars.isEmpty) return BufferPosition(pos.line, 0);
    final withoutLast = chars.skipLast(1);
    return BufferPosition(pos.line, withoutLast.string.length);
  }

  /// Returns the position one grapheme cluster after [pos] on the same line.
  BufferPosition _nextGraphemeBoundary(BufferPosition pos) {
    final line = buffer.lineAt(pos.line);
    final after = line.substring(pos.column);
    final chars = after.characters;
    if (chars.isEmpty) return pos;
    final first = chars.first;
    return BufferPosition(pos.line, pos.column + first.length);
  }

  /// Inserts a newline at the current cursor position.
  void insertNewline() {
    insertText('\n');
  }

  /// Replaces the entire document content.
  void setText(String text) {
    final oldEnd = buffer.endPosition;
    final removedText = buffer.text;
    buffer.setText(text);

    final change = BufferChange(
      oldRange: BufferRange(BufferPosition.zero, oldEnd),
      newRange: BufferRange(BufferPosition.zero, buffer.endPosition),
    );

    undoRedo.record(
      EditOperation(
        oldRange: BufferRange(BufferPosition.zero, oldEnd),
        removedText: removedText,
        newRange: BufferRange(BufferPosition.zero, buffer.endPosition),
        insertedText: text,
      ),
    );

    selection.afterEdit(change);
    _blocks = _blockParser.parse(buffer);
    _tokenizer.clearCache();
    _dirty = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Undo / Redo
  // ---------------------------------------------------------------------------

  /// Undoes the last edit.
  void undo() {
    final pos = undoRedo.undo();
    if (pos != null) {
      selection.moveTo(pos);
      _blocks = _blockParser.parse(buffer);
      _dirty = true;
      notifyListeners();
    }
  }

  /// Redoes the last undone edit.
  void redo() {
    final pos = undoRedo.redo();
    if (pos != null) {
      selection.moveTo(pos);
      _blocks = _blockParser.parse(buffer);
      _dirty = true;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Selection convenience (notify on change)
  // ---------------------------------------------------------------------------

  /// Moves the cursor to [position], collapsing selection.
  void moveCursorTo(BufferPosition position) {
    selection.moveTo(position);
    notifyListeners();
  }

  /// Selects all text.
  void selectAll() {
    selection.selectAll();
    notifyListeners();
  }

  /// Marks the document as clean (e.g., after save).
  void markClean() {
    _dirty = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Line operations
  // ---------------------------------------------------------------------------

  /// Swaps the line at [lineIndex] with the one above it.
  void moveLineUp(int lineIndex) {
    if (lineIndex <= 0 || lineIndex >= buffer.lineCount) return;
    _swapLines(lineIndex - 1, lineIndex);
  }

  /// Swaps the line at [lineIndex] with the one below it.
  void moveLineDown(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= buffer.lineCount - 1) return;
    _swapLines(lineIndex, lineIndex + 1);
  }

  void _swapLines(int a, int b) {
    final textA = buffer.lineAt(a);
    final textB = buffer.lineAt(b);

    // Replace both lines via a single range edit covering lines a..b.
    final rangeStart = BufferPosition(a, 0);
    final rangeEnd = BufferPosition(b, textB.length);
    final range = BufferRange(rangeStart, rangeEnd);
    final oldText = buffer.textInRange(range);
    final newText = '$textB\n$textA';

    buffer.replaceRange(range, newText);

    final change = BufferChange(
      oldRange: range,
      newRange: BufferRange(rangeStart, BufferPosition(b, textA.length)),
    );

    undoRedo.record(
      EditOperation(
        oldRange: range,
        removedText: oldText,
        newRange: BufferRange(rangeStart, BufferPosition(b, textA.length)),
        insertedText: newText,
      ),
    );

    _updateBlocks(change);
    _dirty = true;
    notifyListeners();
  }

  /// Duplicates the line at [lineIndex] below itself.
  void duplicateLine(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= buffer.lineCount) return;
    final lineText = buffer.lineAt(lineIndex);
    final insertPos = BufferPosition(lineIndex, lineText.length);
    final insertedText = '\n$lineText';

    buffer.insert(insertPos, insertedText);

    final newEnd = BufferPosition(lineIndex + 1, lineText.length);
    final change = BufferChange(
      oldRange: BufferRange.collapsed(insertPos),
      newRange: BufferRange(insertPos, newEnd),
    );

    undoRedo.record(
      EditOperation(
        oldRange: BufferRange.collapsed(insertPos),
        removedText: '',
        newRange: BufferRange(insertPos, newEnd),
        insertedText: insertedText,
      ),
    );

    _updateBlocks(change);
    _dirty = true;
    notifyListeners();
  }

  /// Deletes the entire line at [lineIndex].
  void deleteLine(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= buffer.lineCount) return;
    if (buffer.lineCount == 1) {
      // Only one line — just clear it.
      final lineText = buffer.lineAt(0);
      if (lineText.isEmpty) return;
      final range = BufferRange(
        BufferPosition.zero,
        BufferPosition(0, lineText.length),
      );
      _deleteRange(range);
      return;
    }

    final BufferRange range;
    if (lineIndex < buffer.lineCount - 1) {
      // Delete from start of this line to start of next line.
      range = BufferRange(
        BufferPosition(lineIndex, 0),
        BufferPosition(lineIndex + 1, 0),
      );
    } else {
      // Last line — delete from end of previous line to end of this line.
      range = BufferRange(
        BufferPosition(lineIndex - 1, buffer.lineLength(lineIndex - 1)),
        BufferPosition(lineIndex, buffer.lineLength(lineIndex)),
      );
    }
    _deleteRange(range);
  }

  // ---------------------------------------------------------------------------
  // Indent / dedent
  // ---------------------------------------------------------------------------

  /// Adds [indent] (default: two spaces) at the start of each line in the
  /// current selection (or the cursor line if no selection).
  void indentLines({String indent = '  '}) {
    final sel = selection.selection;
    final startLine = sel.start.line;
    final endLine = sel.end.line;

    // Build a single range operation covering all affected lines.
    final rangeStart = BufferPosition(startLine, 0);
    final lastLineLen = buffer.lineLength(endLine);
    final rangeEnd = BufferPosition(endLine, lastLineLen);
    final oldText = buffer.textInRange(BufferRange(rangeStart, rangeEnd));

    final lines = <String>[];
    for (int i = startLine; i <= endLine; i++) {
      lines.add('$indent${buffer.lineAt(i)}');
    }
    final newText = lines.join('\n');

    buffer.replaceRange(BufferRange(rangeStart, rangeEnd), newText);

    final newEnd = BufferPosition(endLine, buffer.lineLength(endLine));
    final change = BufferChange(
      oldRange: BufferRange(rangeStart, rangeEnd),
      newRange: BufferRange(rangeStart, newEnd),
    );

    undoRedo.record(
      EditOperation(
        oldRange: BufferRange(rangeStart, rangeEnd),
        removedText: oldText,
        newRange: BufferRange(rangeStart, newEnd),
        insertedText: newText,
      ),
    );

    // Adjust selection to cover the indented range.
    selection.setSelection(
      BufferPosition(startLine, sel.start.column + indent.length),
      BufferPosition(endLine, sel.end.column + indent.length),
    );

    _updateBlocks(change);
    _dirty = true;
    notifyListeners();
  }

  /// Removes up to [indent.length] leading spaces from each line in the
  /// current selection (or the cursor line if no selection).
  void dedentLines({String indent = '  '}) {
    final sel = selection.selection;
    final startLine = sel.start.line;
    final endLine = sel.end.line;

    final rangeStart = BufferPosition(startLine, 0);
    final lastLineLen = buffer.lineLength(endLine);
    final rangeEnd = BufferPosition(endLine, lastLineLen);
    final oldText = buffer.textInRange(BufferRange(rangeStart, rangeEnd));

    final lines = <String>[];
    final removedPerLine = <int>[];
    for (int i = startLine; i <= endLine; i++) {
      final line = buffer.lineAt(i);
      int removed = 0;
      for (int j = 0; j < indent.length && j < line.length; j++) {
        if (line[j] == ' ') {
          removed++;
        } else {
          break;
        }
      }
      lines.add(line.substring(removed));
      removedPerLine.add(removed);
    }
    final newText = lines.join('\n');

    if (oldText == newText) return; // Nothing to dedent.

    buffer.replaceRange(BufferRange(rangeStart, rangeEnd), newText);

    final newEnd = BufferPosition(endLine, buffer.lineLength(endLine));
    final change = BufferChange(
      oldRange: BufferRange(rangeStart, rangeEnd),
      newRange: BufferRange(rangeStart, newEnd),
    );

    undoRedo.record(
      EditOperation(
        oldRange: BufferRange(rangeStart, rangeEnd),
        removedText: oldText,
        newRange: BufferRange(rangeStart, newEnd),
        insertedText: newText,
      ),
    );

    // Adjust selection — clamp so we never go negative.
    final newStartCol = (sel.start.column - removedPerLine.first).clamp(
      0,
      buffer.lineLength(startLine),
    );
    final newEndCol = (sel.end.column - removedPerLine.last).clamp(
      0,
      buffer.lineLength(endLine),
    );
    selection.setSelection(
      BufferPosition(startLine, newStartCol),
      BufferPosition(endLine, newEndCol),
    );

    _updateBlocks(change);
    _dirty = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Inline formatting (toggle)
  // ---------------------------------------------------------------------------

  /// Toggles inline Markdown formatting around the current selection.
  ///
  /// For bold use `marker = '**'`, italic `'*'`, inline code `` '`' ``,
  /// strikethrough `'~~'`.
  void toggleInlineFormat(String marker) {
    if (!selection.hasSelection) return;

    final sel = selection.selection;
    final selectedText = buffer.textInRange(sel);

    // If already wrapped, unwrap.
    if (selectedText.length >= marker.length * 2 &&
        selectedText.startsWith(marker) &&
        selectedText.endsWith(marker)) {
      final inner = selectedText.substring(
        marker.length,
        selectedText.length - marker.length,
      );
      insertText(inner);
      // Re-select the unwrapped text.
      final newStart = sel.start;
      final newEnd = BufferPosition(
        selection.cursor.line,
        selection.cursor.column,
      );
      selection.setSelection(newStart, newEnd);
      markNeedsNotify();
      return;
    }

    // Wrap with marker.
    final wrapped = '$marker$selectedText$marker';
    insertText(wrapped);
    // Re-select including markers.
    final newStart = sel.start;
    final newEnd = BufferPosition(
      selection.cursor.line,
      selection.cursor.column,
    );
    selection.setSelection(newStart, newEnd);
    markNeedsNotify();
  }

  /// Inserts or wraps a Markdown link `[text](url)`.
  ///
  /// If text is selected, wraps it as the link text with an empty URL
  /// placeholder. Otherwise inserts a template.
  void insertLink() {
    if (selection.hasSelection) {
      final sel = selection.selection;
      final selectedText = buffer.textInRange(sel);
      insertText('[$selectedText](url)');
    } else {
      insertText('[text](url)');
      // Select 'url' so the user can type over it.
      final pos = selection.cursor;
      selection.setSelection(
        BufferPosition(pos.line, pos.column - 4),
        BufferPosition(pos.line, pos.column - 1),
      );
      markNeedsNotify();
    }
  }

  /// Selects the next occurrence of the currently selected text.
  ///
  /// If no text is selected, selects the word at the cursor first.
  void selectNextOccurrence() {
    if (!selection.hasSelection) {
      selection.selectWordAt(selection.cursor);
      notifyListeners();
      return;
    }

    final sel = selection.selection;
    final needle = buffer.textInRange(sel);
    if (needle.isEmpty) return;

    // Search from the end of the current selection.
    final fullText = buffer.text;
    final startOffset = _offsetOf(sel.end);
    var idx = fullText.indexOf(needle, startOffset);
    if (idx == -1) {
      // Wrap around to the beginning.
      idx = fullText.indexOf(needle);
    }
    if (idx == -1) return;

    final newStart = _positionOf(idx);
    final newEnd = _positionOf(idx + needle.length);
    selection.setSelection(newStart, newEnd);
    notifyListeners();
  }

  /// Converts a [BufferPosition] to a flat character offset.
  int _offsetOf(BufferPosition pos) {
    int offset = 0;
    for (int i = 0; i < pos.line; i++) {
      offset += buffer.lineLength(i) + 1; // +1 for '\n'
    }
    return offset + pos.column;
  }

  /// Converts a flat character offset to a [BufferPosition].
  BufferPosition _positionOf(int offset) {
    int remaining = offset;
    for (int i = 0; i < buffer.lineCount; i++) {
      final lineLen = buffer.lineLength(i);
      if (remaining <= lineLen) {
        return BufferPosition(i, remaining);
      }
      remaining -= lineLen + 1; // +1 for '\n'
    }
    return buffer.endPosition;
  }

  /// Notifies listeners that the editor state has changed.
  ///
  /// This is intended for collaborator objects (e.g., [InputHandler],
  /// [ImeClient]) that modify cursor / selection and need to trigger
  /// a repaint without going through the edit API.
  // ignore: invalid_use_of_protected_member
  void markNeedsNotify() {
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Internal
  // ---------------------------------------------------------------------------

  void _deleteSelection() {
    final range = selection.selection;
    _deleteRange(range);
  }

  void _deleteRange(BufferRange range) {
    final removedText = buffer.textInRange(range);
    buffer.delete(range);

    final change = BufferChange(
      oldRange: range,
      newRange: BufferRange.collapsed(range.start),
    );

    undoRedo.record(
      EditOperation(
        oldRange: range,
        removedText: removedText,
        newRange: BufferRange.collapsed(range.start),
        insertedText: '',
      ),
    );

    selection.afterEdit(change);
    _updateBlocks(change);
    _dirty = true;
    notifyListeners();
  }

  void _updateBlocks(BufferChange change) {
    _blocks = _blockParser.incrementalUpdate(buffer, change);
  }

  @override
  void dispose() {
    _tokenizer.clearCache();
    super.dispose();
  }
}
