/// Incremental block-level Markdown parser.
///
/// Parses [LineBuffer] content into a list of [MdBlock]s. After the
/// initial full parse, subsequent edits only re-parse the affected
/// region (O(changed_blocks) instead of O(total_lines)).
library;

import 'line_buffer.dart';
import 'models.dart';

/// A block-level Markdown parser with incremental update support.
class BlockParser {
  List<MdBlock> _blocks = [];

  /// The current list of parsed blocks (read-only view).
  List<MdBlock> get blocks => List<MdBlock>.unmodifiable(_blocks);

  /// Performs a full parse of the [buffer] and returns all blocks.
  List<MdBlock> parse(LineBuffer buffer) {
    _blocks = _parseLines(buffer.lines, 0);
    return blocks;
  }

  /// Incrementally updates the block list after a [change] to [buffer].
  ///
  /// Only re-parses lines in the affected region, then splices the
  /// result into the existing block list.
  List<MdBlock> incrementalUpdate(LineBuffer buffer, BufferChange change) {
    if (_blocks.isEmpty) return parse(buffer);

    // Determine which blocks are affected by the change.
    final firstLine = change.oldRange.start.line;
    final lastOldLine = change.oldRange.end.line;

    // Line shift caused by the edit (lines added - lines removed).
    final oldLineSpan = lastOldLine - firstLine + 1;
    final newLineCount =
        change.newRange.end.line - change.newRange.start.line + 1;
    final lineDelta = newLineCount - oldLineSpan;

    // Find the index range of blocks that overlap the changed lines.
    int firstBlockIdx = _blocks.length;
    int lastBlockIdx = -1;
    for (int i = 0; i < _blocks.length; i++) {
      final b = _blocks[i];
      if (b.endLine >= firstLine && firstBlockIdx > i) firstBlockIdx = i;
      if (b.startLine <= lastOldLine) lastBlockIdx = i;
    }

    if (firstBlockIdx > lastBlockIdx) {
      // No overlap — shouldn't happen, but fall back to full parse.
      return parse(buffer);
    }

    // Expand one block in each direction to handle boundary effects
    // (e.g. merging paragraphs or splitting a block).
    if (firstBlockIdx > 0) firstBlockIdx--;
    if (lastBlockIdx < _blocks.length - 1) lastBlockIdx++;

    final reparseStart = _blocks[firstBlockIdx].startLine;
    final reparseEndOld = _blocks[lastBlockIdx].endLine;
    final reparseEnd = reparseEndOld + lineDelta;

    // Clamp to valid range.
    final safeEnd = reparseEnd.clamp(0, buffer.lineCount - 1);

    // Extract the lines to re-parse.
    final subLines = <String>[];
    for (int i = reparseStart; i <= safeEnd; i++) {
      subLines.add(buffer.lineAt(i));
    }

    final newBlocks = _parseLines(subLines, reparseStart);

    // Shift untouched blocks after the re-parsed region.
    final tail = <MdBlock>[];
    for (int i = lastBlockIdx + 1; i < _blocks.length; i++) {
      final b = _blocks[i];
      tail.add(
        b.copyWith(
          startLine: b.startLine + lineDelta,
          endLine: b.endLine + lineDelta,
        ),
      );
    }

    _blocks = [..._blocks.sublist(0, firstBlockIdx), ...newBlocks, ...tail];

    return blocks;
  }

  // ---------------------------------------------------------------------------
  // Internal line parser
  // ---------------------------------------------------------------------------

  /// Parses [lines] starting at [lineOffset] into blocks.
  static List<MdBlock> _parseLines(List<String> lines, int lineOffset) {
    final blocks = <MdBlock>[];
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];

      // Blank line.
      if (line.trimRight().isEmpty) {
        blocks.add(
          _makeBlock(MdBlockType.blank, lineOffset + i, lineOffset + i, [line]),
        );
        i++;
        continue;
      }

      // Thematic break: ---, ***, ___ (with optional spaces).
      if (_isThematicBreak(line)) {
        blocks.add(
          _makeBlock(
            MdBlockType.thematicBreak,
            lineOffset + i,
            lineOffset + i,
            [line],
          ),
        );
        i++;
        continue;
      }

      // ATX Heading: # to ######.
      final headingMatch = _atxHeadingRe.firstMatch(line);
      if (headingMatch != null) {
        blocks.add(
          _makeBlock(
            MdBlockType.heading,
            lineOffset + i,
            lineOffset + i,
            [line],
            headingLevel: headingMatch.group(1)!.length,
          ),
        );
        i++;
        continue;
      }

      // Fenced code block: ``` or ~~~.
      final fenceMatch = _fenceOpenRe.firstMatch(line);
      if (fenceMatch != null) {
        final fenceChar = fenceMatch.group(1)![0];
        final fenceLen = fenceMatch.group(1)!.length;
        final lang = fenceMatch.group(2)?.trim();
        final startI = i;
        i++;
        while (i < lines.length) {
          if (_isFenceClose(lines[i], fenceChar, fenceLen)) {
            i++;
            break;
          }
          i++;
        }
        final blockLines = lines.sublist(startI, i);
        blocks.add(
          _makeBlock(
            MdBlockType.codeBlock,
            lineOffset + startI,
            lineOffset + i - 1,
            blockLines,
            codeLanguage: (lang != null && lang.isNotEmpty) ? lang : null,
          ),
        );
        continue;
      }

      // Block quote: lines starting with >.
      if (line.trimLeft().startsWith('>')) {
        final startI = i;
        while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
          i++;
        }
        blocks.add(
          _makeBlock(
            MdBlockType.blockQuote,
            lineOffset + startI,
            lineOffset + i - 1,
            lines.sublist(startI, i),
          ),
        );
        continue;
      }

      // Unordered list: starts with -, *, + followed by space.
      if (_ulItemRe.hasMatch(line)) {
        final startI = i;
        i++;
        while (i < lines.length &&
            (_ulItemRe.hasMatch(lines[i]) || _isListContinuation(lines[i]))) {
          i++;
        }
        blocks.add(
          _makeBlock(
            MdBlockType.unorderedList,
            lineOffset + startI,
            lineOffset + i - 1,
            lines.sublist(startI, i),
          ),
        );
        continue;
      }

      // Ordered list: starts with digits followed by . or ) and space.
      if (_olItemRe.hasMatch(line)) {
        final startI = i;
        i++;
        while (i < lines.length &&
            (_olItemRe.hasMatch(lines[i]) || _isListContinuation(lines[i]))) {
          i++;
        }
        blocks.add(
          _makeBlock(
            MdBlockType.orderedList,
            lineOffset + startI,
            lineOffset + i - 1,
            lines.sublist(startI, i),
          ),
        );
        continue;
      }

      // HTML block (simplified: starts with <).
      if (_htmlBlockRe.hasMatch(line)) {
        final startI = i;
        i++;
        // Consume until blank line.
        while (i < lines.length && lines[i].trimRight().isNotEmpty) {
          i++;
        }
        blocks.add(
          _makeBlock(
            MdBlockType.htmlBlock,
            lineOffset + startI,
            lineOffset + i - 1,
            lines.sublist(startI, i),
          ),
        );
        continue;
      }

      // GFM Table: line containing |, with a separator line following.
      if (i + 1 < lines.length &&
          _tableSepRe.hasMatch(lines[i + 1]) &&
          line.contains('|')) {
        final startI = i;
        i += 2; // header + separator
        while (i < lines.length &&
            lines[i].contains('|') &&
            lines[i].trimRight().isNotEmpty) {
          i++;
        }
        blocks.add(
          _makeBlock(
            MdBlockType.table,
            lineOffset + startI,
            lineOffset + i - 1,
            lines.sublist(startI, i),
          ),
        );
        continue;
      }

      // Setext heading: paragraph followed by === or ---.
      if (i + 1 < lines.length) {
        final nextLine = lines[i + 1];
        if (_setextH1Re.hasMatch(nextLine)) {
          blocks.add(
            _makeBlock(
              MdBlockType.heading,
              lineOffset + i,
              lineOffset + i + 1,
              [line, nextLine],
              headingLevel: 1,
            ),
          );
          i += 2;
          continue;
        }
        if (_setextH2Re.hasMatch(nextLine)) {
          blocks.add(
            _makeBlock(
              MdBlockType.heading,
              lineOffset + i,
              lineOffset + i + 1,
              [line, nextLine],
              headingLevel: 2,
            ),
          );
          i += 2;
          continue;
        }
      }

      // Default: paragraph — consume until next blank line or block start.
      {
        final startI = i;
        i++;
        while (i < lines.length && !_isParagraphBreak(lines, i)) {
          i++;
        }
        blocks.add(
          _makeBlock(
            MdBlockType.paragraph,
            lineOffset + startI,
            lineOffset + i - 1,
            lines.sublist(startI, i),
          ),
        );
      }
    }

    return blocks;
  }

  static MdBlock _makeBlock(
    MdBlockType type,
    int startLine,
    int endLine,
    List<String> content, {
    int headingLevel = 0,
    String? codeLanguage,
  }) {
    return MdBlock(
      type: type,
      startLine: startLine,
      endLine: endLine,
      contentHash: _hashLines(content),
      headingLevel: headingLevel,
      codeLanguage: codeLanguage,
    );
  }

  /// Simple hash of lines for cache invalidation.
  static int _hashLines(List<String> lines) {
    int h = 0;
    for (final line in lines) {
      h = (h * 31 + line.hashCode) & 0x7FFFFFFF;
    }
    return h;
  }

  // ---------------------------------------------------------------------------
  // Regex patterns
  // ---------------------------------------------------------------------------

  static final _atxHeadingRe = RegExp(r'^(#{1,6})\s');
  static final _fenceOpenRe = RegExp(r'^(`{3,}|~{3,})\s*(.*)$');
  static final _ulItemRe = RegExp(r'^[\s]{0,3}[-*+]\s');
  static final _olItemRe = RegExp(r'^[\s]{0,3}\d{1,9}[.)]\s');
  static final _htmlBlockRe = RegExp(r'^<[a-zA-Z/!]');
  static final _tableSepRe = RegExp(r'^\|?[\s:-]+\|[\s|:-]*$');
  static final _setextH1Re = RegExp(r'^={3,}\s*$');
  static final _setextH2Re = RegExp(r'^-{3,}\s*$');
  static final _thematicBreakRe = RegExp(r'^[\s]{0,3}([-*_])\s*(\1\s*){2,}$');

  static bool _isThematicBreak(String line) => _thematicBreakRe.hasMatch(line);

  static bool _isFenceClose(String line, String fenceChar, int minLen) {
    final trimmed = line.trimLeft();
    if (trimmed.isEmpty) return false;
    // Count consecutive fence characters at the start.
    int count = 0;
    while (count < trimmed.length && trimmed[count] == fenceChar) {
      count++;
    }
    // After fence characters, only trailing whitespace is allowed.
    for (int i = count; i < trimmed.length; i++) {
      if (trimmed[i] != ' ' && trimmed[i] != '\t') return false;
    }
    return count >= minLen;
  }

  static bool _isListContinuation(String line) {
    // Continuation: indented by at least 2 spaces, or empty line inside list.
    if (line.trimRight().isEmpty) return false;
    return line.startsWith('  ') || line.startsWith('\t');
  }

  static bool _isParagraphBreak(List<String> lines, int i) {
    final line = lines[i];
    if (line.trimRight().isEmpty) return true;
    if (_isThematicBreak(line)) return true;
    if (_atxHeadingRe.hasMatch(line)) return true;
    if (_fenceOpenRe.hasMatch(line)) return true;
    if (line.trimLeft().startsWith('>')) return true;
    if (_ulItemRe.hasMatch(line)) return true;
    if (_olItemRe.hasMatch(line)) return true;
    if (_htmlBlockRe.hasMatch(line)) return true;
    return false;
  }
}
