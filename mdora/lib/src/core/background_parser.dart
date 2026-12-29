/// Background isolate for parsing large documents.
///
/// When the document exceeds a configurable line threshold (default 1000),
/// full re-parses are offloaded to a background isolate via [Isolate.run]
/// to keep the UI thread responsive. Incremental updates remain synchronous
/// because they only re-parse a small region.
library;

import 'dart:isolate';

import 'line_buffer.dart';
import 'models.dart';
import 'block_parser.dart';

/// Parses lines in a background isolate.
///
/// Usage:
/// ```dart
/// final blocks = await BackgroundParser.parse(buffer.lines);
/// ```
class BackgroundParser {
  /// Line-count threshold above which parsing runs in an isolate.
  static int isolateThreshold = 1000;

  /// Parses [lines] into blocks, choosing sync or isolate execution
  /// based on [isolateThreshold].
  static Future<List<MdBlock>> parse(List<String> lines) async {
    if (lines.length < isolateThreshold) {
      return _parseLinesSync(lines);
    }
    return Isolate.run(() => _parseLinesSync(lines));
  }

  /// Synchronous parse used both on the main thread and inside isolates.
  static List<MdBlock> _parseLinesSync(List<String> lines) {
    final buffer = LineBuffer.fromLines(lines);
    final parser = BlockParser();
    return parser.parse(buffer);
  }
}
