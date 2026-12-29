import 'package:mdora/mdora.dart';
import 'package:test/test.dart';

/// Smoke tests verifying that key types are exported correctly.
void main() {
  test('BufferPosition comparison works', () {
    const a = BufferPosition(0, 0);
    const b = BufferPosition(1, 0);
    expect(a < b, isTrue);
    expect(a == const BufferPosition(0, 0), isTrue);
  });

  test('LineBuffer round-trips text', () {
    final buf = LineBuffer.fromText('hello\nworld');
    expect(buf.text, 'hello\nworld');
    expect(buf.lineCount, 2);
  });

  test('BlockParser produces blocks', () {
    final buf = LineBuffer.fromText('# Title\n\nParagraph');
    final blocks = BlockParser().parse(buf);
    expect(blocks, isNotEmpty);
    expect(blocks.first.type, MdBlockType.heading);
  });

  test('parseWikiLinks extracts links', () {
    final links = parseWikiLinks('See [[Page]]');
    expect(links, hasLength(1));
    expect(links[0].target, 'Page');
  });

  test('isAssetUri detects scheme', () {
    expect(isAssetUri('jiezi://asset/abc'), isTrue);
    expect(isAssetUri('https://example.com'), isFalse);
  });

  test('LineTokenizer tokenizes heading', () {
    final t = LineTokenizer();
    final result = t.tokenize('# Hello', LineState.normal);
    expect(result.tokens.first.type, TokenType.headingMarker);
  });
}
