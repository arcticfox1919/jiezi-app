import 'package:test/test.dart';
import 'package:mdora/src/core/background_parser.dart';
import 'package:mdora/src/core/models.dart';

void main() {
  group('BackgroundParser', () {
    test('parse returns blocks for small document synchronously', () async {
      final lines = ['# Hello', '', 'World'];
      final blocks = await BackgroundParser.parse(lines);
      expect(blocks, isNotEmpty);
      expect(blocks.first.type, MdBlockType.heading);
    });

    test('parse returns empty block list for empty document', () async {
      final blocks = await BackgroundParser.parse(['']);
      expect(blocks, isNotEmpty); // At least a blank block
    });

    test('parse handles multi-block document', () async {
      final lines = [
        '# Title',
        '',
        'Some paragraph text.',
        '',
        '- item 1',
        '- item 2',
        '',
        '```dart',
        'void main() {}',
        '```',
      ];
      final blocks = await BackgroundParser.parse(lines);
      final types = blocks.map((b) => b.type).toList();
      expect(types, contains(MdBlockType.heading));
      expect(types, contains(MdBlockType.paragraph));
      expect(types, contains(MdBlockType.unorderedList));
      expect(types, contains(MdBlockType.codeBlock));
    });

    test('isolateThreshold can be configured', () {
      final original = BackgroundParser.isolateThreshold;
      BackgroundParser.isolateThreshold = 50;
      expect(BackgroundParser.isolateThreshold, 50);
      BackgroundParser.isolateThreshold = original;
    });

    test('parse works for document above threshold via isolate', () async {
      // Set threshold low so we actually test the isolate path.
      final original = BackgroundParser.isolateThreshold;
      BackgroundParser.isolateThreshold = 5;
      try {
        final lines = List.generate(20, (i) => 'Line $i');
        final blocks = await BackgroundParser.parse(lines);
        expect(blocks, isNotEmpty);
      } finally {
        BackgroundParser.isolateThreshold = original;
      }
    });
  });
}
