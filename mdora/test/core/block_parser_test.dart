import 'package:mdora/src/core/block_parser.dart';
import 'package:mdora/src/core/line_buffer.dart';
import 'package:mdora/src/core/models.dart';
import 'package:test/test.dart';

void main() {
  late BlockParser parser;

  setUp(() {
    parser = BlockParser();
  });

  group('BlockParser full parse', () {
    test('empty buffer yields one blank block', () {
      final buf = LineBuffer.empty();
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.blank);
    });

    test('single paragraph', () {
      final buf = LineBuffer.fromText('Hello world');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.paragraph);
      expect(blocks[0].startLine, 0);
      expect(blocks[0].endLine, 0);
    });

    test('ATX headings h1 through h6', () {
      final buf = LineBuffer.fromText(
        '# H1\n## H2\n### H3\n#### H4\n##### H5\n###### H6',
      );
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(6));
      for (int i = 0; i < 6; i++) {
        expect(blocks[i].type, MdBlockType.heading);
        expect(blocks[i].headingLevel, i + 1);
      }
    });

    test('fenced code block with language', () {
      final buf = LineBuffer.fromText('```rust\nfn main() {}\n```');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.codeBlock);
      expect(blocks[0].codeLanguage, 'rust');
      expect(blocks[0].startLine, 0);
      expect(blocks[0].endLine, 2);
    });

    test('fenced code block without language', () {
      final buf = LineBuffer.fromText('```\ncode\n```');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.codeBlock);
      expect(blocks[0].codeLanguage, isNull);
    });

    test('tilde fenced code block', () {
      final buf = LineBuffer.fromText('~~~\ncode\n~~~');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.codeBlock);
    });

    test('block quote', () {
      final buf = LineBuffer.fromText('> quote line 1\n> quote line 2');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.blockQuote);
      expect(blocks[0].lineCount, 2);
    });

    test('unordered list', () {
      final buf = LineBuffer.fromText('- item 1\n- item 2\n- item 3');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.unorderedList);
      expect(blocks[0].lineCount, 3);
    });

    test('ordered list', () {
      final buf = LineBuffer.fromText('1. first\n2. second');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.orderedList);
    });

    test('thematic break', () {
      final buf = LineBuffer.fromText('---');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.thematicBreak);
    });

    test('thematic break variants', () {
      for (final br in ['---', '***', '___', '- - -', '* * *']) {
        final buf = LineBuffer.fromText(br);
        final blocks = parser.parse(buf);
        expect(blocks.first.type, MdBlockType.thematicBreak, reason: br);
      }
    });

    test('paragraph and heading', () {
      final buf = LineBuffer.fromText('Hello\n\n# Heading');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(3));
      expect(blocks[0].type, MdBlockType.paragraph);
      expect(blocks[1].type, MdBlockType.blank);
      expect(blocks[2].type, MdBlockType.heading);
    });

    test('GFM table', () {
      final buf = LineBuffer.fromText('| A | B |\n|---|---|\n| 1 | 2 |');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.table);
      expect(blocks[0].lineCount, 3);
    });

    test('setext heading level 1', () {
      final buf = LineBuffer.fromText('Title\n===');
      final blocks = parser.parse(buf);
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.heading);
      expect(blocks[0].headingLevel, 1);
      expect(blocks[0].lineCount, 2);
    });

    test('setext heading level 2', () {
      final buf = LineBuffer.fromText('Title\n---');
      final blocks = parser.parse(buf);
      // "---" alone is thematic break, but after text it's setext h2.
      expect(blocks, hasLength(1));
      expect(blocks[0].type, MdBlockType.heading);
      expect(blocks[0].headingLevel, 2);
    });

    test('complex mixed document', () {
      const md = '''# Title

Some paragraph
with multiple lines.

- item a
- item b

> A quote

```dart
void main() {}
```

---

1. one
2. two''';
      final buf = LineBuffer.fromText(md);
      final blocks = parser.parse(buf);
      // Count expected block types.
      final types = blocks.map((b) => b.type).toList();
      expect(types, contains(MdBlockType.heading));
      expect(types, contains(MdBlockType.paragraph));
      expect(types, contains(MdBlockType.unorderedList));
      expect(types, contains(MdBlockType.blockQuote));
      expect(types, contains(MdBlockType.codeBlock));
      expect(types, contains(MdBlockType.thematicBreak));
      expect(types, contains(MdBlockType.orderedList));
    });
  });

  group('BlockParser contentHash', () {
    test('same content yields same hash', () {
      final buf1 = LineBuffer.fromText('# Title');
      final buf2 = LineBuffer.fromText('# Title');
      final b1 = BlockParser().parse(buf1);
      final b2 = BlockParser().parse(buf2);
      expect(b1[0].contentHash, b2[0].contentHash);
    });

    test('different content yields different hash', () {
      final buf1 = LineBuffer.fromText('# Title A');
      final buf2 = LineBuffer.fromText('# Title B');
      final b1 = BlockParser().parse(buf1);
      final b2 = BlockParser().parse(buf2);
      expect(b1[0].contentHash, isNot(b2[0].contentHash));
    });
  });

  group('BlockParser incremental update', () {
    test('insert a new line updates blocks correctly', () {
      final buf = LineBuffer.fromText('# Heading\n\nParagraph');
      parser.parse(buf);

      // Insert a new paragraph line after the blank.
      buf.insert(const BufferPosition(2, 0), 'New line\n');

      // Simulate the change.
      final change = BufferChange(
        oldRange: BufferRange.collapsed(const BufferPosition(2, 0)),
        newRange: BufferRange(
          const BufferPosition(2, 0),
          const BufferPosition(3, 0),
        ),
      );

      final updated = parser.incrementalUpdate(buf, change);

      // Verify heading is still there.
      expect(updated.first.type, MdBlockType.heading);
      expect(updated.first.startLine, 0);

      // Verify the paragraph(s) exist.
      final paragraphs = updated
          .where((b) => b.type == MdBlockType.paragraph)
          .toList();
      expect(paragraphs, isNotEmpty);
    });

    test('modify a heading keeps other blocks stable', () {
      final buf = LineBuffer.fromText('# A\n\n## B\n\nParagraph');
      parser.parse(buf);

      // Change "# A" to "# A modified".
      buf.replaceLine(0, '# A modified');

      final change = BufferChange(
        oldRange: BufferRange(
          const BufferPosition(0, 0),
          const BufferPosition(0, 3),
        ),
        newRange: BufferRange(
          const BufferPosition(0, 0),
          const BufferPosition(0, 12),
        ),
      );

      final updated = parser.incrementalUpdate(buf, change);

      // Both headings and paragraph should be present.
      final headings = updated
          .where((b) => b.type == MdBlockType.heading)
          .toList();
      expect(headings, hasLength(2));
      expect(updated.any((b) => b.type == MdBlockType.paragraph), isTrue);
    });

    test('incremental result matches full re-parse', () {
      final buf = LineBuffer.fromText('# Title\n\nSome text\n\n- a\n- b');
      parser.parse(buf);

      // Insert a new heading after the first blank.
      buf.insert(const BufferPosition(2, 0), '## New\n\n');

      final change = BufferChange(
        oldRange: BufferRange.collapsed(const BufferPosition(2, 0)),
        newRange: BufferRange(
          const BufferPosition(2, 0),
          const BufferPosition(4, 0),
        ),
      );

      final incremental = parser.incrementalUpdate(buf, change);

      // Do a fresh full parse for comparison.
      final fresh = BlockParser().parse(buf);

      expect(incremental.length, fresh.length);
      for (int i = 0; i < fresh.length; i++) {
        expect(
          incremental[i].type,
          fresh[i].type,
          reason: 'block $i type mismatch',
        );
        expect(
          incremental[i].startLine,
          fresh[i].startLine,
          reason: 'block $i startLine mismatch',
        );
        expect(
          incremental[i].endLine,
          fresh[i].endLine,
          reason: 'block $i endLine mismatch',
        );
      }
    });
  });

  group('BlockParser line ranges are contiguous', () {
    test('blocks cover all lines without gaps or overlaps', () {
      const md = '# H\n\nparagraph\n\n```\ncode\n```\n\n- a\n- b';
      final buf = LineBuffer.fromText(md);
      final blocks = parser.parse(buf);

      int expectedLine = 0;
      for (final b in blocks) {
        expect(
          b.startLine,
          expectedLine,
          reason: 'gap before block at line ${b.startLine}',
        );
        expect(b.endLine, greaterThanOrEqualTo(b.startLine));
        expectedLine = b.endLine + 1;
      }
      expect(
        expectedLine,
        buf.lineCount,
        reason: 'blocks should cover all lines',
      );
    });
  });
}
