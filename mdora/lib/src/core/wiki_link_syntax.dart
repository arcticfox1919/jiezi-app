/// WikiLink parser: extracts `[[target]]` and `[[target|display]]` links.
///
/// The parser uses a linear scan matching the server-side `backlink.rs`
/// implementation (O(n) per line, single pass).
library;

import 'models.dart';

/// Extracts all [WikiLink]s from a single line of text.
///
/// Supports two forms:
/// - `[[target]]` — display text equals target
/// - `[[target|display]]` — explicit display text
///
/// Nested brackets and empty targets are rejected.
List<WikiLink> parseWikiLinks(String line) {
  final results = <WikiLink>[];
  final len = line.length;
  int i = 0;

  while (i < len - 3) {
    // Look for opening `[[`.
    if (line.codeUnitAt(i) == 0x5B && line.codeUnitAt(i + 1) == 0x5B) {
      final start = i;
      i += 2; // skip `[[`

      String? target;
      String? display;
      final buf = StringBuffer();

      bool found = false;
      while (i < len - 1) {
        final c = line.codeUnitAt(i);

        // Closing `]]`.
        if (c == 0x5D && line.codeUnitAt(i + 1) == 0x5D) {
          if (target == null) {
            target = buf.toString().trim();
          } else {
            display = buf.toString().trim();
          }
          i += 2;
          found = true;
          break;
        }

        // Pipe separator — first part is target, rest is display.
        if (c == 0x7C && target == null) {
          target = buf.toString().trim();
          buf.clear();
          i++;
          continue;
        }

        // Nested `[[` — abort this link.
        if (c == 0x5B && i + 1 < len && line.codeUnitAt(i + 1) == 0x5B) {
          break;
        }

        buf.writeCharCode(c);
        i++;
      }

      if (found && target != null && target.isNotEmpty) {
        results.add(
          WikiLink(
            target: target,
            display: (display != null && display.isNotEmpty) ? display : target,
            startOffset: start,
            endOffset: i,
          ),
        );
      }
      // If not found, i already advanced past the problematic region.
    } else {
      i++;
    }
  }

  return results;
}

/// Extracts all WikiLinks from multiple lines.
///
/// Returns a flat list of [WikiLink]s. The [startOffset] and [endOffset]
/// in each result are relative to the respective line.
/// The returned map keys are zero-based line indices.
Map<int, List<WikiLink>> parseWikiLinksInLines(List<String> lines) {
  final result = <int, List<WikiLink>>{};
  for (int i = 0; i < lines.length; i++) {
    final links = parseWikiLinks(lines[i]);
    if (links.isNotEmpty) {
      result[i] = links;
    }
  }
  return result;
}
