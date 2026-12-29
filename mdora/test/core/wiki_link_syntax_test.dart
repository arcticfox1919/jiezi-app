import 'package:mdora/src/core/wiki_link_syntax.dart';
import 'package:test/test.dart';

void main() {
  group('parseWikiLinks', () {
    test('simple link', () {
      final links = parseWikiLinks('See [[MyPage]] for info.');
      expect(links, hasLength(1));
      expect(links[0].target, 'MyPage');
      expect(links[0].display, 'MyPage');
      expect(links[0].startOffset, 4);
      expect(links[0].endOffset, 14);
    });

    test('link with display text', () {
      final links = parseWikiLinks('Go to [[MyPage|click here]].');
      expect(links, hasLength(1));
      expect(links[0].target, 'MyPage');
      expect(links[0].display, 'click here');
    });

    test('multiple links in one line', () {
      final links = parseWikiLinks('[[A]] and [[B|show B]]');
      expect(links, hasLength(2));
      expect(links[0].target, 'A');
      expect(links[1].target, 'B');
      expect(links[1].display, 'show B');
    });

    test('empty target is rejected', () {
      final links = parseWikiLinks('[[]]');
      expect(links, isEmpty);
    });

    test('whitespace-only target is rejected', () {
      final links = parseWikiLinks('[[  ]]');
      expect(links, isEmpty);
    });

    test('nested brackets abort the outer link', () {
      final links = parseWikiLinks('[[outer [[inner]]]]');
      // The inner `[[` aborts the outer parse, but `[[inner]]` still parses.
      expect(links, hasLength(1));
      expect(links[0].target, 'inner');
    });

    test('unclosed link is ignored', () {
      final links = parseWikiLinks('[[unclosed');
      expect(links, isEmpty);
    });

    test('trims whitespace from target and display', () {
      final links = parseWikiLinks('[[ Target | Display ]]');
      expect(links, hasLength(1));
      expect(links[0].target, 'Target');
      expect(links[0].display, 'Display');
    });

    test('no links in plain text', () {
      final links = parseWikiLinks('just plain text');
      expect(links, isEmpty);
    });

    test('single bracket does not trigger', () {
      final links = parseWikiLinks('[not a link]');
      expect(links, isEmpty);
    });

    test('handles unicode targets', () {
      final links = parseWikiLinks('[[知识库]]');
      expect(links, hasLength(1));
      expect(links[0].target, '知识库');
      expect(links[0].display, '知识库');
    });

    test('pipe with empty display uses target', () {
      final links = parseWikiLinks('[[Target|]]');
      // Empty display after pipe — display is trimmed => empty, falls back to target.
      expect(links, hasLength(1));
      expect(links[0].target, 'Target');
      expect(links[0].display, 'Target');
    });
  });

  group('parseWikiLinksInLines', () {
    test('returns map of line index to links', () {
      final result = parseWikiLinksInLines([
        'No links here.',
        'See [[Page1]].',
        'Also [[Page2|Alt]] and [[Page3]].',
      ]);
      expect(result.containsKey(0), isFalse);
      expect(result[1], hasLength(1));
      expect(result[2], hasLength(2));
    });

    test('empty lines list returns empty map', () {
      expect(parseWikiLinksInLines([]), isEmpty);
    });
  });
}
