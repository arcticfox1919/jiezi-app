/// Performance benchmark tests for mdora core engine.
///
/// Validates that critical operations complete within acceptable
/// time budgets on large documents (10k+ lines).
library;

import 'package:test/test.dart';

import 'package:mdora/src/core/block_parser.dart';
import 'package:mdora/src/core/line_buffer.dart';
import 'package:mdora/src/core/line_tokenizer.dart';
import 'package:mdora/src/core/models.dart';

/// Generates a realistic Markdown document with [lineCount] lines.
///
/// Includes headings, paragraphs, code blocks, lists, tables, and
/// inline formatting to exercise all parser paths.
String _generateDocument(int lineCount) {
  final sb = StringBuffer();
  for (var i = 0; i < lineCount; i++) {
    final mod = i % 30;
    switch (mod) {
      case 0:
        sb.writeln('# Heading at line $i');
      case 1:
      case 2:
      case 3:
        sb.writeln(
          'This is a **paragraph** with _italic_ and `code` at line $i. '
          'It also has a [link](https://example.com) and ~~strikethrough~~.',
        );
      case 4:
        sb.writeln('');
      case 5:
        sb.writeln('## Section $i');
      case 6:
        sb.writeln('```dart');
      case 7:
      case 8:
        sb.writeln('  void main() { print("line $i"); }');
      case 9:
        sb.writeln('```');
      case 10:
        sb.writeln('');
      case 11:
      case 12:
      case 13:
        sb.writeln('- List item $i with **bold** text');
      case 14:
        sb.writeln('  1. Nested ordered item $i');
      case 15:
        sb.writeln('');
      case 16:
        sb.writeln('> Blockquote at line $i with `inline code`');
      case 17:
        sb.writeln('> continued quote with *emphasis*');
      case 18:
        sb.writeln('');
      case 19:
        sb.writeln('| Col A | Col B | Col C |');
      case 20:
        sb.writeln('|-------|-------|-------|');
      case 21:
      case 22:
        sb.writeln('| cell $i | **bold** | `code` |');
      case 23:
        sb.writeln('');
      case 24:
        sb.writeln('---');
      case 25:
        sb.writeln('');
      case 26:
        sb.writeln('### Sub-section $i');
      case 27:
      case 28:
        sb.writeln(
          'Another paragraph with [[WikiLink]] and '
          '![image](https://example.com/img.png) at line $i.',
        );
      case 29:
        sb.writeln('');
    }
  }
  return sb.toString();
}

/// Measures wall-clock time of [fn] over [iterations] runs and returns
/// the average duration.
Duration _benchmark(int iterations, void Function() fn) {
  // Warm-up run (not measured).
  fn();

  final sw = Stopwatch()..start();
  for (var i = 0; i < iterations; i++) {
    fn();
  }
  sw.stop();
  return sw.elapsed ~/ iterations;
}

void main() {
  // -------------------------------------------------------------------------
  // LineBuffer
  // -------------------------------------------------------------------------

  group('LineBuffer performance', () {
    test('construct 10k-line buffer under 50 ms', () {
      final doc = _generateDocument(10000);
      final elapsed = _benchmark(5, () {
        LineBuffer.fromText(doc);
      });
      // ignore: avoid_print
      print('LineBuffer(10k) avg: ${elapsed.inMilliseconds} ms');
      expect(elapsed.inMilliseconds, lessThan(50));
    });

    test('construct 50k-line buffer under 300 ms', () {
      final doc = _generateDocument(50000);
      final elapsed = _benchmark(3, () {
        LineBuffer.fromText(doc);
      });
      // ignore: avoid_print
      print('LineBuffer(50k) avg: ${elapsed.inMilliseconds} ms');
      expect(elapsed.inMilliseconds, lessThan(300));
    });

    test('single-line insert in 10k buffer under 1 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      const midLine = 5000;
      final elapsed = _benchmark(100, () {
        final pos = BufferPosition(midLine, 0);
        buf.insert(pos, 'Inserted text');
        // Undo the insert to keep buffer stable.
        buf.delete(
          BufferRange(BufferPosition(midLine, 0), BufferPosition(midLine, 13)),
        );
      });
      // ignore: avoid_print
      print(
        'LineBuffer insert+undo (10k) avg: '
        '${elapsed.inMicroseconds} µs',
      );
      expect(elapsed.inMilliseconds, lessThan(1));
    });

    test('textInRange on 10k buffer under 5 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final elapsed = _benchmark(50, () {
        buf.textInRange(
          BufferRange(
            const BufferPosition(1000, 0),
            const BufferPosition(2000, 0),
          ),
        );
      });
      // ignore: avoid_print
      print('textInRange(1000 lines) avg: ${elapsed.inMilliseconds} ms');
      expect(elapsed.inMilliseconds, lessThan(5));
    });
  });

  // -------------------------------------------------------------------------
  // BlockParser
  // -------------------------------------------------------------------------

  group('BlockParser performance', () {
    test('full parse 10k lines under 50 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final parser = BlockParser();
      final elapsed = _benchmark(5, () {
        parser.parse(buf);
      });
      // ignore: avoid_print
      print('BlockParser.parse(10k) avg: ${elapsed.inMilliseconds} ms');
      expect(elapsed.inMilliseconds, lessThan(50));
    });

    test('full parse 50k lines under 300 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(50000));
      final parser = BlockParser();
      final elapsed = _benchmark(3, () {
        parser.parse(buf);
      });
      // ignore: avoid_print
      print('BlockParser.parse(50k) avg: ${elapsed.inMilliseconds} ms');
      expect(elapsed.inMilliseconds, lessThan(300));
    });

    test('incremental update (single line edit) under 2 ms on 10k doc', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final parser = BlockParser();
      parser.parse(buf);

      const midLine = 5000;
      final col = buf.lineLength(midLine);

      // Perform the edit once.
      buf.insert(BufferPosition(midLine, col), ' appended');

      // Create a change descriptor for the incremental parse.
      final change = BufferChange(
        oldRange: BufferRange(
          BufferPosition(midLine, col),
          BufferPosition(midLine, col),
        ),
        newRange: BufferRange(
          BufferPosition(midLine, col),
          BufferPosition(midLine, col + 9),
        ),
      );

      final elapsed = _benchmark(100, () {
        parser.incrementalUpdate(buf, change);
      });
      // ignore: avoid_print
      print(
        'BlockParser.incrementalUpdate(10k, 1-line) avg: '
        '${elapsed.inMicroseconds} µs',
      );
      expect(elapsed.inMilliseconds, lessThan(2));
    });

    test('incremental update (multi-line insert) under 5 ms on 10k doc', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final parser = BlockParser();
      parser.parse(buf);

      const insertLine = 5000;
      const insertText =
          '```python\n'
          'def hello():\n'
          '    print("hello")\n'
          '    return 42\n'
          '```\n'
          '\n'
          '- item 1\n'
          '- item 2\n'
          '- item 3\n';

      // Perform the edit once.
      buf.insert(BufferPosition(insertLine, 0), insertText);

      final change = BufferChange(
        oldRange: BufferRange(
          BufferPosition(insertLine, 0),
          BufferPosition(insertLine, 0),
        ),
        newRange: BufferRange(
          BufferPosition(insertLine, 0),
          BufferPosition(insertLine + 9, 0),
        ),
      );

      final elapsed = _benchmark(50, () {
        parser.incrementalUpdate(buf, change);
      });
      // ignore: avoid_print
      print(
        'BlockParser.incrementalUpdate(10k, 10-line insert) avg: '
        '${elapsed.inMicroseconds} µs',
      );
      expect(elapsed.inMilliseconds, lessThan(5));
    });
  });

  // -------------------------------------------------------------------------
  // LineTokenizer
  // -------------------------------------------------------------------------

  group('LineTokenizer performance', () {
    late LineTokenizer tokenizer;

    setUp(() {
      tokenizer = LineTokenizer();
    });

    test('tokenize 10k lines under 100 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final elapsed = _benchmark(5, () {
        var state = LineState.normal;
        for (var i = 0; i < buf.lineCount; i++) {
          final result = tokenizer.tokenize(buf.lineAt(i), state);
          state = result.nextState;
        }
      });
      // ignore: avoid_print
      print(
        'LineTokenizer all lines (10k) avg: '
        '${elapsed.inMilliseconds} ms',
      );
      expect(elapsed.inMilliseconds, lessThan(100));
    });

    test('tokenize 50k lines under 500 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(50000));
      final elapsed = _benchmark(3, () {
        var state = LineState.normal;
        for (var i = 0; i < buf.lineCount; i++) {
          final result = tokenizer.tokenize(buf.lineAt(i), state);
          state = result.nextState;
        }
      });
      // ignore: avoid_print
      print(
        'LineTokenizer all lines (50k) avg: '
        '${elapsed.inMilliseconds} ms',
      );
      expect(elapsed.inMilliseconds, lessThan(500));
    });

    test('tokenize single complex line under 50 µs', () {
      const line =
          'This has **bold**, _italic_, `code`, '
          '[link](url), ![img](src), ~~strike~~, and [[wiki|link]].';
      final elapsed = _benchmark(1000, () {
        tokenizer.tokenize(line, LineState.normal);
      });
      // ignore: avoid_print
      print(
        'LineTokenizer single complex line avg: '
        '${elapsed.inMicroseconds} µs',
      );
      expect(elapsed.inMicroseconds, lessThan(50));
    });
  });

  // -------------------------------------------------------------------------
  // Full pipeline: buffer → parse → tokenize
  // -------------------------------------------------------------------------

  group('Full pipeline performance', () {
    test('10k-line document: load + parse + tokenize under 200 ms', () {
      final doc = _generateDocument(10000);
      final elapsed = _benchmark(3, () {
        final buf = LineBuffer.fromText(doc);
        final parser = BlockParser();
        parser.parse(buf);

        final tokenizer = LineTokenizer();
        var state = LineState.normal;
        for (var i = 0; i < buf.lineCount; i++) {
          final result = tokenizer.tokenize(buf.lineAt(i), state);
          state = result.nextState;
        }
      });
      // ignore: avoid_print
      print('Full pipeline (10k): ${elapsed.inMilliseconds} ms');
      expect(elapsed.inMilliseconds, lessThan(200));
    });

    test('typing simulation: 1000 keystrokes on 10k doc under 2s total', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final parser = BlockParser();
      parser.parse(buf);
      final tokenizer = LineTokenizer();

      // Simulate 1000 single-character inserts at a fixed position.
      final sw = Stopwatch()..start();
      for (var i = 0; i < 1000; i++) {
        const line = 100;
        final col = i;
        final pos = BufferPosition(line, col);
        buf.insert(pos, 'x');

        final change = BufferChange(
          oldRange: BufferRange.collapsed(pos),
          newRange: BufferRange(pos, BufferPosition(line, col + 1)),
        );
        parser.incrementalUpdate(buf, change);

        // Re-tokenize only the affected line (simulating real behavior).
        tokenizer.tokenize(buf.lineAt(line), LineState.normal);
      }
      sw.stop();

      // ignore: avoid_print
      print(
        'Typing sim (1000 chars on 10k doc): '
        '${sw.elapsedMilliseconds} ms',
      );
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });

    test('typing simulation: per-keystroke latency under 2 ms', () {
      final buf = LineBuffer.fromText(_generateDocument(10000));
      final parser = BlockParser();
      parser.parse(buf);
      final tokenizer = LineTokenizer();

      // Measure individual keystroke latency.
      var maxLatency = Duration.zero;
      final latencies = <int>[];

      for (var i = 0; i < 200; i++) {
        const line = 5000;
        final col = i;
        final pos = BufferPosition(line, col);

        final sw = Stopwatch()..start();
        buf.insert(pos, 'k');
        final change = BufferChange(
          oldRange: BufferRange.collapsed(pos),
          newRange: BufferRange(pos, BufferPosition(line, col + 1)),
        );
        parser.incrementalUpdate(buf, change);
        tokenizer.tokenize(buf.lineAt(line), LineState.normal);
        sw.stop();

        latencies.add(sw.elapsedMicroseconds);
        if (sw.elapsed > maxLatency) maxLatency = sw.elapsed;
      }

      latencies.sort();
      final p50 = latencies[latencies.length ~/ 2];
      final p99 = latencies[(latencies.length * 0.99).floor()];

      // ignore: avoid_print
      print(
        'Keystroke latency: p50=${p50}µs  p99=${p99}µs  '
        'max=${maxLatency.inMicroseconds}µs',
      );
      // p99 is the meaningful metric; max can spike due to GC/OS scheduling.
      expect(p99, lessThan(2000), reason: 'p99 must be under 2 ms');
      expect(
        maxLatency.inMilliseconds,
        lessThan(5),
        reason: 'max should stay under 5 ms even with GC jitter',
      );
    });
  });
}
