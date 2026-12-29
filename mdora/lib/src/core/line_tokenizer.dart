/// Line-level Markdown tokenizer for syntax highlighting.
///
/// Scans a single line to produce a flat list of [LineToken]s used
/// by the editor to build styled [TextSpan]s. Tokens are cached
/// per-line (keyed by content string) so unchanged lines skip
/// tokenization entirely.
library;

/// The kind of inline syntax a token represents.
enum TokenType {
  /// Plain text without any special formatting.
  text,

  /// Bold text (`**...**` or `__...__`).
  bold,

  /// Italic text (`*...*` or `_..._`).
  italic,

  /// Bold-italic text (`***...***`).
  boldItalic,

  /// Inline code (`` `...` ``).
  inlineCode,

  /// Strikethrough text (`~~...~~`).
  strikethrough,

  /// A link `[text](url)`.
  link,

  /// An image `![alt](url)`.
  image,

  /// A WikiLink `[[target]]` or `[[target|display]]`.
  wikiLink,

  /// Heading marker (`# `, `## `, etc.).
  headingMarker,

  /// List bullet or number marker.
  listMarker,

  /// Block quote marker (`> `).
  quoteMarker,

  /// Code fence marker (` ``` ` or `~~~`).
  codeFence,

  /// Horizontal rule (`---`, `***`, `___`).
  horizontalRule,

  /// An HTML tag.
  htmlTag,

  /// Escape sequence (`\*`, `\[`, etc.).
  escape,
}

/// A contiguous span of text with a uniform [type].
class LineToken {
  /// The token type.
  final TokenType type;

  /// Start offset (inclusive) within the line.
  final int start;

  /// End offset (exclusive) within the line.
  final int end;

  const LineToken({required this.type, required this.start, required this.end});

  /// The length of this token in characters.
  int get length => end - start;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LineToken &&
          type == other.type &&
          start == other.start &&
          end == other.end;

  @override
  int get hashCode => Object.hash(type, start, end);

  @override
  String toString() => 'LineToken($type, $start-$end)';
}

/// Tracks cross-line state for tokens that span multiple lines
/// (e.g. fenced code blocks).
class LineState {
  /// Whether we are currently inside a fenced code block.
  final bool inFencedCode;

  /// The fence character (`` ` `` or `~`) if inside a fenced block.
  final String? fenceChar;

  /// The minimum fence length for closing.
  final int fenceLength;

  const LineState({
    this.inFencedCode = false,
    this.fenceChar,
    this.fenceLength = 0,
  });

  static const normal = LineState();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LineState &&
          inFencedCode == other.inFencedCode &&
          fenceChar == other.fenceChar &&
          fenceLength == other.fenceLength;

  @override
  int get hashCode => Object.hash(inFencedCode, fenceChar, fenceLength);
}

class _CacheEntry {
  final LineTokenResult result;
  const _CacheEntry(this.result);
}

/// A line-level Markdown tokenizer with per-line caching.
class LineTokenizer {
  /// Cache: line content → (inputState, tokens).
  final Map<String, _CacheEntry> _cache = {};

  /// Tokenizes a single [line] given the [state] from the previous line.
  ///
  /// Returns the tokens for the line and the [LineState] to pass
  /// to the next line.
  LineTokenResult tokenize(String line, LineState state) {
    final cacheKey = '${state.hashCode}:$line';
    final cached = _cache[cacheKey];
    if (cached != null) {
      return cached.result;
    }

    final result = _tokenizeLine(line, state);
    _cache[cacheKey] = _CacheEntry(result);

    // Evict old entries if cache grows too large.
    if (_cache.length > 5000) {
      final keysToRemove = _cache.keys.take(_cache.length - 4000).toList();
      for (final key in keysToRemove) {
        _cache.remove(key);
      }
    }

    return result;
  }

  /// Invalidates cache entries for lines that changed.
  void invalidateLines(Iterable<String> oldContents) {
    for (final content in oldContents) {
      _cache.removeWhere((key, _) => key.endsWith(':$content'));
    }
  }

  /// Clears the entire cache.
  void clearCache() => _cache.clear();

  // ---------------------------------------------------------------------------
  // Internal tokenization
  // ---------------------------------------------------------------------------

  static LineTokenResult _tokenizeLine(String line, LineState state) {
    // Inside a fenced code block: entire line is inline code
    // unless it's a closing fence.
    if (state.inFencedCode) {
      if (_isFenceClose(line, state.fenceChar!, state.fenceLength)) {
        return LineTokenResult(
          tokens: [
            LineToken(type: TokenType.codeFence, start: 0, end: line.length),
          ],
          nextState: LineState.normal,
        );
      }
      return LineTokenResult(
        tokens: [
          LineToken(type: TokenType.inlineCode, start: 0, end: line.length),
        ],
        nextState: state,
      );
    }

    // Check for fence opening.
    final fenceMatch = _fenceOpenRe.firstMatch(line);
    if (fenceMatch != null) {
      final fenceStr = fenceMatch.group(1)!;
      return LineTokenResult(
        tokens: [
          LineToken(type: TokenType.codeFence, start: 0, end: line.length),
        ],
        nextState: LineState(
          inFencedCode: true,
          fenceChar: fenceStr[0],
          fenceLength: fenceStr.length,
        ),
      );
    }

    // Normal line: scan for inline tokens.
    final tokens = _scanInlineTokens(line);
    return LineTokenResult(tokens: tokens, nextState: LineState.normal);
  }

  static List<LineToken> _scanInlineTokens(String line) {
    final tokens = <LineToken>[];
    final len = line.length;
    int pos = 0;
    int textStart = 0;

    void flushText(int end) {
      if (end > textStart) {
        tokens.add(LineToken(type: TokenType.text, start: textStart, end: end));
      }
    }

    // Check for line-level prefixes first.
    final prefixToken = _matchLinePrefix(line);
    if (prefixToken != null) {
      tokens.add(prefixToken);
      pos = prefixToken.end;
      textStart = pos;
    }

    while (pos < len) {
      final c = line.codeUnitAt(pos);

      // Escape: backslash followed by a punctuation character.
      if (c == 0x5C &&
          pos + 1 < len &&
          _isEscapable(line.codeUnitAt(pos + 1))) {
        flushText(pos);
        tokens.add(LineToken(type: TokenType.escape, start: pos, end: pos + 2));
        pos += 2;
        textStart = pos;
        continue;
      }

      // Inline code: backtick(s).
      if (c == 0x60) {
        final ticks = _countRun(line, pos, 0x60);
        final closeIdx = _findClosingBackticks(line, pos + ticks, ticks);
        if (closeIdx != -1) {
          flushText(pos);
          final end = closeIdx + ticks;
          tokens.add(
            LineToken(type: TokenType.inlineCode, start: pos, end: end),
          );
          pos = end;
          textStart = pos;
          continue;
        }
      }

      // WikiLink: [[...]]
      if (c == 0x5B && pos + 1 < len && line.codeUnitAt(pos + 1) == 0x5B) {
        final closeIdx = line.indexOf(']]', pos + 2);
        if (closeIdx != -1) {
          flushText(pos);
          final end = closeIdx + 2;
          tokens.add(LineToken(type: TokenType.wikiLink, start: pos, end: end));
          pos = end;
          textStart = pos;
          continue;
        }
      }

      // Image: ![...](...) — must check before link.
      if (c == 0x21 && pos + 1 < len && line.codeUnitAt(pos + 1) == 0x5B) {
        final end = _matchLinkOrImage(line, pos + 1);
        if (end != -1) {
          flushText(pos);
          tokens.add(LineToken(type: TokenType.image, start: pos, end: end));
          pos = end;
          textStart = pos;
          continue;
        }
      }

      // Link: [...](...) — but not preceded by !.
      if (c == 0x5B && (pos == 0 || line.codeUnitAt(pos - 1) != 0x21)) {
        // Make sure it's not a WikiLink.
        if (pos + 1 >= len || line.codeUnitAt(pos + 1) != 0x5B) {
          final end = _matchLinkOrImage(line, pos);
          if (end != -1) {
            flushText(pos);
            tokens.add(LineToken(type: TokenType.link, start: pos, end: end));
            pos = end;
            textStart = pos;
            continue;
          }
        }
      }

      // Strikethrough: ~~...~~
      if (c == 0x7E && pos + 1 < len && line.codeUnitAt(pos + 1) == 0x7E) {
        final closeIdx = line.indexOf('~~', pos + 2);
        if (closeIdx != -1) {
          flushText(pos);
          final end = closeIdx + 2;
          tokens.add(
            LineToken(type: TokenType.strikethrough, start: pos, end: end),
          );
          pos = end;
          textStart = pos;
          continue;
        }
      }

      // Bold / Italic / BoldItalic: *, **, ***
      if (c == 0x2A || c == 0x5F) {
        final run = _countRun(line, pos, c);
        final result = _matchEmphasis(line, pos, run, c);
        if (result != null) {
          flushText(pos);
          tokens.add(result);
          pos = result.end;
          textStart = pos;
          continue;
        }
      }

      // HTML tag.
      if (c == 0x3C) {
        final end = _matchHtmlTag(line, pos);
        if (end != -1) {
          flushText(pos);
          tokens.add(LineToken(type: TokenType.htmlTag, start: pos, end: end));
          pos = end;
          textStart = pos;
          continue;
        }
      }

      pos++;
    }

    flushText(len);
    return tokens;
  }

  /// Matches a line-level prefix (heading marker, list marker, etc.).
  static LineToken? _matchLinePrefix(String line) {
    // ATX heading.
    final headingMatch = RegExp(r'^(#{1,6})\s').firstMatch(line);
    if (headingMatch != null) {
      return LineToken(
        type: TokenType.headingMarker,
        start: 0,
        end: headingMatch.end,
      );
    }

    // Block quote.
    final quoteMatch = RegExp(r'^(\s*>+\s?)').firstMatch(line);
    if (quoteMatch != null) {
      return LineToken(
        type: TokenType.quoteMarker,
        start: 0,
        end: quoteMatch.end,
      );
    }

    // Horizontal rule.
    if (RegExp(r'^[\s]{0,3}([-*_])\s*(\1\s*){2,}$').hasMatch(line)) {
      return LineToken(
        type: TokenType.horizontalRule,
        start: 0,
        end: line.length,
      );
    }

    // Unordered list marker.
    final ulMatch = RegExp(r'^(\s{0,3}[-*+]\s)').firstMatch(line);
    if (ulMatch != null) {
      return LineToken(type: TokenType.listMarker, start: 0, end: ulMatch.end);
    }

    // Ordered list marker.
    final olMatch = RegExp(r'^(\s{0,3}\d{1,9}[.)]\s)').firstMatch(line);
    if (olMatch != null) {
      return LineToken(type: TokenType.listMarker, start: 0, end: olMatch.end);
    }

    return null;
  }

  static int _countRun(String line, int pos, int charCode) {
    int count = 0;
    while (pos + count < line.length &&
        line.codeUnitAt(pos + count) == charCode) {
      count++;
    }
    return count;
  }

  static int _findClosingBackticks(String line, int start, int count) {
    int pos = start;
    while (pos <= line.length - count) {
      if (line.codeUnitAt(pos) == 0x60) {
        final run = _countRun(line, pos, 0x60);
        if (run == count) return pos;
        pos += run;
      } else {
        pos++;
      }
    }
    return -1;
  }

  /// Tries to match a `[text](url)` pattern starting at [pos].
  /// Returns the end offset (exclusive) or -1.
  static int _matchLinkOrImage(String line, int pos) {
    if (pos >= line.length || line.codeUnitAt(pos) != 0x5B) return -1;
    final closeBracket = _findUnescaped(line, pos + 1, 0x5D);
    if (closeBracket == -1) return -1;
    if (closeBracket + 1 >= line.length ||
        line.codeUnitAt(closeBracket + 1) != 0x28) {
      return -1;
    }
    final closeParen = _findUnescaped(line, closeBracket + 2, 0x29);
    if (closeParen == -1) return -1;
    return closeParen + 1;
  }

  static int _findUnescaped(String line, int start, int charCode) {
    for (int i = start; i < line.length; i++) {
      if (line.codeUnitAt(i) == charCode) return i;
      if (line.codeUnitAt(i) == 0x5C) i++; // skip escaped char
    }
    return -1;
  }

  /// Matches emphasis spans (* or _).
  static LineToken? _matchEmphasis(
    String line,
    int pos,
    int run,
    int charCode,
  ) {
    final marker = String.fromCharCode(charCode);

    if (run >= 3) {
      // Try bold-italic first.
      final close = line.indexOf(marker * 3, pos + 3);
      if (close != -1) {
        return LineToken(
          type: TokenType.boldItalic,
          start: pos,
          end: close + 3,
        );
      }
    }

    if (run >= 2) {
      // Try bold.
      final close = line.indexOf(marker * 2, pos + 2);
      if (close != -1) {
        return LineToken(type: TokenType.bold, start: pos, end: close + 2);
      }
    }

    if (run == 1) {
      // Try italic — find matching single marker not preceded by same marker.
      for (int i = pos + 1; i < line.length; i++) {
        if (line.codeUnitAt(i) == charCode) {
          // Ensure it's a single marker (not part of ** or ***).
          final nextRun = _countRun(line, i, charCode);
          if (nextRun == 1) {
            return LineToken(type: TokenType.italic, start: pos, end: i + 1);
          }
          i += nextRun - 1;
        }
      }
    }

    return null;
  }

  /// Matches an HTML tag at [pos]. Returns end offset or -1.
  static int _matchHtmlTag(String line, int pos) {
    if (pos >= line.length || line.codeUnitAt(pos) != 0x3C) return -1;
    final close = line.indexOf('>', pos + 1);
    if (close == -1) return -1;
    // Basic validation: must have at least one letter after <.
    if (pos + 1 < line.length &&
        (RegExp(r'[a-zA-Z/!]').hasMatch(line[pos + 1]))) {
      return close + 1;
    }
    return -1;
  }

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

  static final _fenceOpenRe = RegExp(r'^(`{3,}|~{3,})\s*(.*)$');

  static bool _isEscapable(int charCode) {
    // CommonMark punctuation characters that can be escaped.
    const escapable = {
      0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2A, // !"#$%&'()*
      0x2B, 0x2C, 0x2D, 0x2E, 0x2F, // +,-./
      0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F, 0x40, // :;<=>?@
      0x5B, 0x5C, 0x5D, 0x5E, 0x5F, 0x60, // [\]^_`
      0x7B, 0x7C, 0x7D, 0x7E, // {|}~
    };
    return escapable.contains(charCode);
  }
}

/// Result of tokenizing a single line.
class LineTokenResult {
  /// The tokens for this line (sorted by start offset, non-overlapping).
  final List<LineToken> tokens;

  /// The state to carry forward to the next line.
  final LineState nextState;

  const LineTokenResult({required this.tokens, required this.nextState});
}
