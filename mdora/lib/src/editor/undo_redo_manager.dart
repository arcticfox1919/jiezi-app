/// Operation-based undo/redo manager.
///
/// Stores [EditOperation]s on a stack. Consecutive single-character
/// inserts within [mergeDuration] (default 300 ms) are merged into
/// one operation so that undo reverses an entire typing burst.
library;

import '../core/line_buffer.dart';
import '../core/models.dart';

/// A reversible edit operation on a [LineBuffer].
class EditOperation {
  /// The range in the old buffer that was replaced.
  final BufferRange oldRange;

  /// The text that was removed from [oldRange].
  final String removedText;

  /// The range in the new buffer after the edit.
  final BufferRange newRange;

  /// The text that was inserted.
  final String insertedText;

  /// Timestamp when this operation was created.
  final DateTime timestamp;

  EditOperation({
    required this.oldRange,
    required this.removedText,
    required this.newRange,
    required this.insertedText,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  String toString() =>
      'EditOperation(removed="$removedText", inserted="$insertedText")';
}

/// Manages undo/redo stacks of [EditOperation]s.
class UndoRedoManager {
  final LineBuffer _buffer;

  final List<EditOperation> _undoStack = [];
  final List<EditOperation> _redoStack = [];

  /// Duration within which consecutive single-char inserts are merged.
  final Duration mergeDuration;

  /// Maximum number of operations kept on the undo stack.
  final int maxStackSize;

  UndoRedoManager(
    this._buffer, {
    this.mergeDuration = const Duration(milliseconds: 300),
    this.maxStackSize = 500,
  });

  /// Whether an undo operation is available.
  bool get canUndo => _undoStack.isNotEmpty;

  /// Whether a redo operation is available.
  bool get canRedo => _redoStack.isNotEmpty;

  /// Records a new edit operation.
  ///
  /// Clears the redo stack (any redoable future is discarded).
  /// Merges with the previous operation if eligible.
  void record(EditOperation op) {
    _redoStack.clear();

    if (_shouldMerge(op)) {
      _mergeWithLast(op);
    } else {
      _undoStack.add(op);
    }

    // Trim if stack exceeds max size.
    if (_undoStack.length > maxStackSize) {
      _undoStack.removeAt(0);
    }
  }

  /// Undoes the last operation, returning the cursor position to restore.
  ///
  /// Returns the [BufferPosition] to place the cursor at after undo,
  /// or `null` if there is nothing to undo.
  BufferPosition? undo() {
    if (_undoStack.isEmpty) return null;
    final op = _undoStack.removeLast();

    // Apply the reverse: replace the inserted text with the removed text.
    _buffer.replaceRange(op.newRange, op.removedText);

    // Push the inverse onto redo.
    _redoStack.add(op);

    return op.oldRange.end;
  }

  /// Redoes the last undone operation, returning the cursor position.
  ///
  /// Returns the [BufferPosition] to place the cursor at after redo,
  /// or `null` if there is nothing to redo.
  BufferPosition? redo() {
    if (_redoStack.isEmpty) return null;
    final op = _redoStack.removeLast();

    // Re-apply the original edit.
    _buffer.replaceRange(op.oldRange, op.insertedText);

    _undoStack.add(op);

    return op.newRange.end;
  }

  /// Clears both undo and redo stacks.
  void clear() {
    _undoStack.clear();
    _redoStack.clear();
  }

  // ---------------------------------------------------------------------------
  // Merge logic
  // ---------------------------------------------------------------------------

  bool _shouldMerge(EditOperation op) {
    if (_undoStack.isEmpty) return false;
    final last = _undoStack.last;

    // Only merge single-character inserts (no deletions).
    if (op.insertedText.length != 1) return false;
    if (op.removedText.isNotEmpty) return false;
    if (last.insertedText.isEmpty) return false;
    if (last.removedText.isNotEmpty) return false;

    // Must be consecutive (new insert starts where last ended).
    if (op.oldRange.start != last.newRange.end) return false;

    // Must be within merge duration.
    if (op.timestamp.difference(last.timestamp) > mergeDuration) return false;

    // Don't merge across newlines.
    if (op.insertedText == '\n' || last.insertedText.endsWith('\n')) {
      return false;
    }

    // Don't merge if last char was a space and current is also a space
    // (word boundary).
    if (last.insertedText.endsWith(' ') && op.insertedText == ' ') {
      return false;
    }

    return true;
  }

  void _mergeWithLast(EditOperation op) {
    final last = _undoStack.removeLast();

    _undoStack.add(
      EditOperation(
        oldRange: last.oldRange,
        removedText: last.removedText,
        newRange: BufferRange(last.newRange.start, op.newRange.end),
        insertedText: last.insertedText + op.insertedText,
        timestamp: op.timestamp,
      ),
    );
  }
}
