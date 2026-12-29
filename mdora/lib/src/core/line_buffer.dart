/// A line-oriented text buffer optimized for incremental edits.
///
/// Stores text as `List<String>` (one element per line, no trailing newline).
/// Mutations are O(affected_lines) rather than O(total_characters).
library;

import 'models.dart';

/// Callback signature for buffer change notifications.
typedef BufferChangeCallback = void Function(BufferChange change);

/// Describes a change that occurred in the buffer.
class BufferChange {
  /// The range in the *old* buffer that was replaced.
  final BufferRange oldRange;

  /// The range in the *new* buffer that was inserted.
  final BufferRange newRange;

  const BufferChange({required this.oldRange, required this.newRange});

  @override
  String toString() => 'BufferChange(old=$oldRange, new=$newRange)';
}

/// A mutable, line-oriented text buffer.
///
/// Lines are stored without trailing newline characters.
/// An empty buffer contains exactly one empty line.
class LineBuffer {
  final List<String> _lines;
  final List<BufferChangeCallback> _listeners = [];

  /// Creates a buffer from the given [text].
  ///
  /// The text is split on newline boundaries; trailing newlines do *not*
  /// produce an extra empty line.
  factory LineBuffer.fromText(String text) {
    final lines = text.isEmpty ? [''] : text.split('\n');
    // Remove trailing empty line caused by a trailing newline.
    if (lines.length > 1 && lines.last.isEmpty && text.endsWith('\n')) {
      lines.removeLast();
    }
    return LineBuffer._(lines);
  }

  /// Creates a buffer from a list of lines (each without trailing newline).
  factory LineBuffer.fromLines(List<String> lines) {
    return LineBuffer._(lines.isEmpty ? [''] : List<String>.of(lines));
  }

  LineBuffer._(this._lines);

  /// Creates an empty buffer (one empty line).
  factory LineBuffer.empty() => LineBuffer._(['']);

  // ---------------------------------------------------------------------------
  // Read API
  // ---------------------------------------------------------------------------

  /// The number of lines in the buffer.
  int get lineCount => _lines.length;

  /// Returns the content of the line at [index] (zero-based).
  String lineAt(int index) => _lines[index];

  /// The length (character count) of line [index].
  int lineLength(int index) => _lines[index].length;

  /// An unmodifiable view of all lines.
  List<String> get lines => List<String>.unmodifiable(_lines);

  /// Reconstructs the full text with newline separators.
  String get text => _lines.join('\n');

  /// Returns the total character count (including newline separators).
  int get length {
    if (_lines.isEmpty) return 0;
    int total = 0;
    for (final line in _lines) {
      total += line.length;
    }
    // Add newline separators between lines.
    total += _lines.length - 1;
    return total;
  }

  /// Returns the text within the given [range].
  String textInRange(BufferRange range) {
    if (range.isCollapsed) return '';
    if (range.start.line == range.end.line) {
      return _lines[range.start.line].substring(
        range.start.column,
        range.end.column,
      );
    }
    final buffer = StringBuffer();
    // First line (from start column to end)
    buffer.write(_lines[range.start.line].substring(range.start.column));
    // Middle lines (full)
    for (int i = range.start.line + 1; i < range.end.line; i++) {
      buffer.write('\n');
      buffer.write(_lines[i]);
    }
    // Last line (from start to end column)
    buffer.write('\n');
    buffer.write(_lines[range.end.line].substring(0, range.end.column));
    return buffer.toString();
  }

  /// Returns a [BufferPosition] clamped to valid buffer coordinates.
  BufferPosition clamp(BufferPosition pos) {
    final line = pos.line.clamp(0, _lines.length - 1);
    final col = pos.column.clamp(0, _lines[line].length);
    return BufferPosition(line, col);
  }

  /// The position at the very end of the buffer.
  BufferPosition get endPosition =>
      BufferPosition(_lines.length - 1, _lines.last.length);

  // ---------------------------------------------------------------------------
  // Write API
  // ---------------------------------------------------------------------------

  /// Replaces the text in [range] with [newText].
  ///
  /// This is the single primitive mutation from which all other edits
  /// (insert, delete, replaceLine, etc.) can be derived.
  void replaceRange(BufferRange range, String newText) {
    final start = clamp(range.start);
    final end = clamp(range.end);

    // Build the replacement lines.
    final prefix = _lines[start.line].substring(0, start.column);
    final suffix = _lines[end.line].substring(end.column);
    final insertLines = newText.split('\n');
    insertLines[0] = prefix + insertLines[0];
    insertLines[insertLines.length - 1] =
        insertLines[insertLines.length - 1] + suffix;

    // Splice into the line list.
    _lines.replaceRange(start.line, end.line + 1, insertLines);

    final newEnd = BufferPosition(
      start.line + insertLines.length - 1,
      insertLines.length == 1
          ? start.column + newText.length
          : insertLines.last.length - suffix.length,
    );

    _notifyChange(
      BufferChange(
        oldRange: BufferRange(start, end),
        newRange: BufferRange(start, newEnd),
      ),
    );
  }

  /// Inserts [text] at the given [position].
  void insert(BufferPosition position, String text) {
    replaceRange(BufferRange.collapsed(position), text);
  }

  /// Deletes text within the given [range].
  void delete(BufferRange range) {
    replaceRange(range, '');
  }

  /// Replaces the entire content of line [index] with [newContent].
  void replaceLine(int index, String newContent) {
    replaceRange(
      BufferRange(
        BufferPosition(index, 0),
        BufferPosition(index, _lines[index].length),
      ),
      newContent,
    );
  }

  /// Sets the entire buffer content from [text].
  void setText(String text) {
    final oldEnd = endPosition;
    _lines.clear();
    final newLines = text.isEmpty ? [''] : text.split('\n');
    if (newLines.length > 1 && newLines.last.isEmpty && text.endsWith('\n')) {
      newLines.removeLast();
    }
    _lines.addAll(newLines);

    _notifyChange(
      BufferChange(
        oldRange: BufferRange(BufferPosition.zero, oldEnd),
        newRange: BufferRange(BufferPosition.zero, endPosition),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Listeners
  // ---------------------------------------------------------------------------

  /// Registers a listener that is called on every mutation.
  void addListener(BufferChangeCallback callback) {
    _listeners.add(callback);
  }

  /// Removes a previously registered listener.
  void removeListener(BufferChangeCallback callback) {
    _listeners.remove(callback);
  }

  void _notifyChange(BufferChange change) {
    for (final cb in _listeners) {
      cb(change);
    }
  }
}
