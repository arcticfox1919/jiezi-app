/// Core data models for the mdora editor.
library;

/// A position within the text buffer, indexed by line and column.
class BufferPosition implements Comparable<BufferPosition> {
  /// Zero-based line index.
  final int line;

  /// Zero-based column (character) index within the line.
  final int column;

  const BufferPosition(this.line, this.column);

  /// The origin position (0, 0).
  static const zero = BufferPosition(0, 0);

  BufferPosition copyWith({int? line, int? column}) =>
      BufferPosition(line ?? this.line, column ?? this.column);

  @override
  int compareTo(BufferPosition other) {
    final lineCmp = line.compareTo(other.line);
    return lineCmp != 0 ? lineCmp : column.compareTo(other.column);
  }

  bool operator <(BufferPosition other) => compareTo(other) < 0;
  bool operator <=(BufferPosition other) => compareTo(other) <= 0;
  bool operator >(BufferPosition other) => compareTo(other) > 0;
  bool operator >=(BufferPosition other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BufferPosition && line == other.line && column == other.column;

  @override
  int get hashCode => Object.hash(line, column);

  @override
  String toString() => 'BufferPosition($line, $column)';
}

/// A range within the text buffer, defined by a [start] and [end] position.
///
/// The range is always normalized so that [start] <= [end].
class BufferRange {
  final BufferPosition start;
  final BufferPosition end;

  BufferRange(BufferPosition a, BufferPosition b)
    : start = a <= b ? a : b,
      end = a <= b ? b : a;

  /// A collapsed (empty) range at the given position.
  BufferRange.collapsed(BufferPosition pos) : start = pos, end = pos;

  /// Whether the range is collapsed (zero-length).
  bool get isCollapsed => start == end;

  /// Whether the range spans multiple lines.
  bool get isMultiLine => start.line != end.line;

  /// Whether this range contains the given [position].
  bool contains(BufferPosition position) =>
      position >= start && position <= end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BufferRange && start == other.start && end == other.end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'BufferRange($start, $end)';
}

/// The type of a parsed Markdown block.
enum MdBlockType {
  /// ATX or Setext heading (# ... or underlined).
  heading,

  /// Normal paragraph text.
  paragraph,

  /// Fenced or indented code block.
  codeBlock,

  /// Unordered list.
  unorderedList,

  /// Ordered list.
  orderedList,

  /// Block quote (> ...).
  blockQuote,

  /// Thematic break (---, ***, ___).
  thematicBreak,

  /// HTML block.
  htmlBlock,

  /// Table (GFM).
  table,

  /// A blank line separator.
  blank,
}

/// A parsed Markdown block with its line range and metadata.
class MdBlock {
  /// The type of this block.
  final MdBlockType type;

  /// First line index (inclusive, zero-based).
  final int startLine;

  /// Last line index (inclusive, zero-based).
  final int endLine;

  /// Hash of the block content for cache invalidation.
  final int contentHash;

  /// Heading level (1-6), only meaningful when [type] is [MdBlockType.heading].
  final int headingLevel;

  /// The info string from a fenced code block (language tag).
  final String? codeLanguage;

  const MdBlock({
    required this.type,
    required this.startLine,
    required this.endLine,
    required this.contentHash,
    this.headingLevel = 0,
    this.codeLanguage,
  });

  /// Number of lines this block spans.
  int get lineCount => endLine - startLine + 1;

  MdBlock copyWith({
    MdBlockType? type,
    int? startLine,
    int? endLine,
    int? contentHash,
    int? headingLevel,
    String? codeLanguage,
  }) => MdBlock(
    type: type ?? this.type,
    startLine: startLine ?? this.startLine,
    endLine: endLine ?? this.endLine,
    contentHash: contentHash ?? this.contentHash,
    headingLevel: headingLevel ?? this.headingLevel,
    codeLanguage: codeLanguage ?? this.codeLanguage,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MdBlock &&
          type == other.type &&
          startLine == other.startLine &&
          endLine == other.endLine &&
          contentHash == other.contentHash;

  @override
  int get hashCode => Object.hash(type, startLine, endLine, contentHash);

  @override
  String toString() =>
      'MdBlock($type, lines $startLine-$endLine, hash=$contentHash)';
}

/// A parsed WikiLink reference: `[[target]]` or `[[target|display]]`.
class WikiLink {
  /// The link target (page/note title).
  final String target;

  /// The display text; defaults to [target] if not specified.
  final String display;

  /// Start offset within the source line.
  final int startOffset;

  /// End offset (exclusive) within the source line.
  final int endOffset;

  const WikiLink({
    required this.target,
    required this.display,
    required this.startOffset,
    required this.endOffset,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WikiLink &&
          target == other.target &&
          display == other.display &&
          startOffset == other.startOffset &&
          endOffset == other.endOffset;

  @override
  int get hashCode => Object.hash(target, display, startOffset, endOffset);

  @override
  String toString() =>
      'WikiLink($target, display=$display, $startOffset-$endOffset)';
}
