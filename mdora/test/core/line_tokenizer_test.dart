import 'package:mdora/src/core/line_tokenizer.dart';
import 'package:test/test.dart';

void main() {
  late LineTokenizer tokenizer;

  setUp(() {
    tokenizer = LineTokenizer();
  });

  group('LineTokenizer plain text', () {
    test('plain text produces single text token', () {
      final result = tokenizer.tokenize('Hello world', LineState.normal);
      expect(result.tokens, hasLength(1));
      expect(result.tokens[0].type, TokenType.text);
      expect(result.tokens[0].start, 0);
      expect(result.tokens[0].end, 11);
    });

    test('empty line produces no tokens', () {
      final result = tokenizer.tokenize('', LineState.normal);
      expect(result.tokens, isEmpty);
    });
  });

  group('LineTokenizer headings', () {
    test('ATX heading marker detected', () {
      final result = tokenizer.tokenize('## Heading text', LineState.normal);
      expect(result.tokens.first.type, TokenType.headingMarker);
      expect(result.tokens.first.end, 3); // "## "
    });
  });

  group('LineTokenizer inline code', () {
    test('backtick inline code', () {
      final result = tokenizer.tokenize('Use `code` here', LineState.normal);
      final codeTokens = result.tokens.where(
        (t) => t.type == TokenType.inlineCode,
      );
      expect(codeTokens, hasLength(1));
      expect(codeTokens.first.start, 4);
      expect(codeTokens.first.end, 10);
    });

    test('double backtick inline code', () {
      final result = tokenizer.tokenize('Use ``co`de`` here', LineState.normal);
      final codeTokens = result.tokens.where(
        (t) => t.type == TokenType.inlineCode,
      );
      expect(codeTokens, hasLength(1));
    });
  });

  group('LineTokenizer bold and italic', () {
    test('bold with double asterisks', () {
      final result = tokenizer.tokenize(
        'This is **bold** text',
        LineState.normal,
      );
      final bold = result.tokens.where((t) => t.type == TokenType.bold);
      expect(bold, hasLength(1));
    });

    test('italic with single asterisk', () {
      final result = tokenizer.tokenize(
        'This is *italic* text',
        LineState.normal,
      );
      final italic = result.tokens.where((t) => t.type == TokenType.italic);
      expect(italic, hasLength(1));
    });

    test('bold-italic with triple asterisks', () {
      final result = tokenizer.tokenize(
        'This is ***bold italic*** text',
        LineState.normal,
      );
      final bi = result.tokens.where((t) => t.type == TokenType.boldItalic);
      expect(bi, hasLength(1));
    });
  });

  group('LineTokenizer strikethrough', () {
    test('detects ~~text~~', () {
      final result = tokenizer.tokenize('~~deleted~~', LineState.normal);
      final st = result.tokens.where((t) => t.type == TokenType.strikethrough);
      expect(st, hasLength(1));
      expect(st.first.start, 0);
      expect(st.first.end, 11);
    });
  });

  group('LineTokenizer links', () {
    test('markdown link', () {
      final result = tokenizer.tokenize(
        '[click](https://example.com)',
        LineState.normal,
      );
      final links = result.tokens.where((t) => t.type == TokenType.link);
      expect(links, hasLength(1));
    });

    test('markdown image', () {
      final result = tokenizer.tokenize(
        '![alt](https://img.png)',
        LineState.normal,
      );
      final images = result.tokens.where((t) => t.type == TokenType.image);
      expect(images, hasLength(1));
    });
  });

  group('LineTokenizer WikiLink', () {
    test('simple wikilink', () {
      final result = tokenizer.tokenize('See [[MyPage]]', LineState.normal);
      final wl = result.tokens.where((t) => t.type == TokenType.wikiLink);
      expect(wl, hasLength(1));
      expect(wl.first.start, 4);
      expect(wl.first.end, 14);
    });

    test('wikilink with display text', () {
      final result = tokenizer.tokenize(
        'Go to [[Page|show]]',
        LineState.normal,
      );
      final wl = result.tokens.where((t) => t.type == TokenType.wikiLink);
      expect(wl, hasLength(1));
    });
  });

  group('LineTokenizer fenced code blocks', () {
    test('fence opening detected', () {
      final result = tokenizer.tokenize('```rust', LineState.normal);
      expect(result.tokens, hasLength(1));
      expect(result.tokens[0].type, TokenType.codeFence);
      expect(result.nextState.inFencedCode, isTrue);
      expect(result.nextState.fenceChar, '`');
      expect(result.nextState.fenceLength, 3);
    });

    test('lines inside fence are inline code', () {
      const state = LineState(
        inFencedCode: true,
        fenceChar: '`',
        fenceLength: 3,
      );
      final result = tokenizer.tokenize('let x = 1;', state);
      expect(result.tokens, hasLength(1));
      expect(result.tokens[0].type, TokenType.inlineCode);
      expect(result.nextState.inFencedCode, isTrue);
    });

    test('fence closing restores normal state', () {
      const state = LineState(
        inFencedCode: true,
        fenceChar: '`',
        fenceLength: 3,
      );
      final result = tokenizer.tokenize('```', state);
      expect(result.tokens, hasLength(1));
      expect(result.tokens[0].type, TokenType.codeFence);
      expect(result.nextState, LineState.normal);
    });

    test('tilde fence', () {
      final open = tokenizer.tokenize('~~~python', LineState.normal);
      expect(open.nextState.inFencedCode, isTrue);
      expect(open.nextState.fenceChar, '~');

      final body = tokenizer.tokenize('print(1)', open.nextState);
      expect(body.tokens[0].type, TokenType.inlineCode);

      final close = tokenizer.tokenize('~~~', body.nextState);
      expect(close.nextState, LineState.normal);
    });
  });

  group('LineTokenizer list markers', () {
    test('unordered list marker', () {
      final result = tokenizer.tokenize('- item text', LineState.normal);
      expect(result.tokens.first.type, TokenType.listMarker);
      expect(result.tokens.first.end, 2);
    });

    test('ordered list marker', () {
      final result = tokenizer.tokenize('1. item text', LineState.normal);
      expect(result.tokens.first.type, TokenType.listMarker);
      expect(result.tokens.first.end, 3);
    });
  });

  group('LineTokenizer quote marker', () {
    test('block quote prefix', () {
      final result = tokenizer.tokenize('> quoted text', LineState.normal);
      expect(result.tokens.first.type, TokenType.quoteMarker);
    });
  });

  group('LineTokenizer escapes', () {
    test('escaped asterisk', () {
      final result = tokenizer.tokenize(
        r'This \* is escaped',
        LineState.normal,
      );
      final escapes = result.tokens.where((t) => t.type == TokenType.escape);
      expect(escapes, hasLength(1));
    });
  });

  group('LineTokenizer horizontal rule', () {
    test('--- detected as horizontal rule', () {
      final result = tokenizer.tokenize('---', LineState.normal);
      expect(result.tokens, hasLength(1));
      expect(result.tokens[0].type, TokenType.horizontalRule);
    });
  });

  group('LineTokenizer caching', () {
    test('second call with same input uses cache', () {
      const line = 'Hello **world**';
      final r1 = tokenizer.tokenize(line, LineState.normal);
      final r2 = tokenizer.tokenize(line, LineState.normal);
      // Results should be identical (same list instance from cache).
      expect(identical(r1, r2), isTrue);
    });

    test('clearCache invalidates entries', () {
      const line = 'test';
      final r1 = tokenizer.tokenize(line, LineState.normal);
      tokenizer.clearCache();
      final r2 = tokenizer.tokenize(line, LineState.normal);
      expect(identical(r1, r2), isFalse);
      expect(r1.tokens.length, r2.tokens.length);
    });
  });

  group('LineTokenizer token coverage', () {
    test('tokens cover entire line without gaps', () {
      const line = '# Hello **world** and `code`';
      final result = tokenizer.tokenize(line, LineState.normal);
      final tokens = result.tokens;

      // Verify coverage.
      int pos = 0;
      for (final t in tokens) {
        expect(t.start, pos, reason: 'gap at offset $pos');
        pos = t.end;
      }
      expect(pos, line.length, reason: 'tokens must cover entire line');
    });
  });

  group('LineTokenizer HTML tag', () {
    test('simple HTML tag', () {
      final result = tokenizer.tokenize('Use <br> here', LineState.normal);
      final tags = result.tokens.where((t) => t.type == TokenType.htmlTag);
      expect(tags, hasLength(1));
    });
  });
}
