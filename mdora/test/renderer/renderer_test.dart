import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdora/mdora.dart';

void main() {
  group('MdoraRenderEngine', () {
    late MdoraRenderEngine engine;

    setUp(() {
      engine = MdoraRenderEngine(maxCacheSize: 10);
    });

    test('builds a heading widget', () {
      final buffer = LineBuffer.fromText('# Hello');
      final blocks = BlockParser().parse(buffer);
      final theme = MdoraPreviewTheme.dark();
      final widget = engine.build(blocks.first, buffer, theme);
      expect(widget, isA<RepaintBoundary>());
    });

    test('caches widgets by content hash', () {
      final buffer = LineBuffer.fromText('# Hello');
      final blocks = BlockParser().parse(buffer);
      final theme = MdoraPreviewTheme.dark();
      final w1 = engine.build(blocks.first, buffer, theme);
      final w2 = engine.build(blocks.first, buffer, theme);
      expect(identical(w1, w2), isTrue);
    });

    test('clearCache removes all cached widgets', () {
      final buffer = LineBuffer.fromText('Hello');
      final blocks = BlockParser().parse(buffer);
      final theme = MdoraPreviewTheme.dark();
      final w1 = engine.build(blocks.first, buffer, theme);
      engine.clearCache();
      final w2 = engine.build(blocks.first, buffer, theme);
      expect(identical(w1, w2), isFalse);
    });

    test('invalidate removes specific hashes', () {
      final buffer = LineBuffer.fromText('Hello');
      final blocks = BlockParser().parse(buffer);
      final theme = MdoraPreviewTheme.dark();
      final w1 = engine.build(blocks.first, buffer, theme);
      engine.invalidate([blocks.first.contentHash]);
      final w2 = engine.build(blocks.first, buffer, theme);
      expect(identical(w1, w2), isFalse);
    });

    test('evicts entries when cache exceeds maxCacheSize', () {
      final theme = MdoraPreviewTheme.dark();
      // Fill the cache with 10 entries.
      for (int i = 0; i < 10; i++) {
        final buffer = LineBuffer.fromText('Line $i');
        final blocks = BlockParser().parse(buffer);
        engine.build(blocks.first, buffer, theme);
      }
      // Add one more to trigger eviction.
      final buffer = LineBuffer.fromText('Overflow');
      final blocks = BlockParser().parse(buffer);
      engine.build(blocks.first, buffer, theme);
      // Should succeed without error.
    });

    test('register overrides a builder', () {
      engine.register(MdBlockType.heading, (
        lines,
        block,
        theme, {
        onLinkTap,
        onWikiLinkTap,
      }) {
        return const SizedBox.shrink();
      });
      final buffer = LineBuffer.fromText('# Hello');
      final blocks = BlockParser().parse(buffer);
      final theme = MdoraPreviewTheme.dark();
      final widget = engine.build(blocks.first, buffer, theme);
      final child = (widget as RepaintBoundary).child;
      expect(child, isA<SizedBox>());
    });

    test('builds all standard block types without error', () {
      final md = '''# Heading

Paragraph text.

- item 1
- item 2

1. first
2. second

> quote

---

```
code block
```

| A | B |
|---|---|
| 1 | 2 |
''';
      final buffer = LineBuffer.fromText(md);
      final blocks = BlockParser().parse(buffer);
      final theme = MdoraPreviewTheme.dark();
      for (final block in blocks) {
        final widget = engine.build(block, buffer, theme);
        expect(widget, isA<Widget>());
      }
    });
  });

  group('MdoraPreviewTheme', () {
    test('dark creates valid theme', () {
      final theme = MdoraPreviewTheme.dark();
      expect(theme.bodyStyle, isNotNull);
      expect(theme.headingStyles.length, 6);
      expect(theme.blockSpacing, greaterThan(0));
    });

    test('light creates valid theme', () {
      final theme = MdoraPreviewTheme.light();
      expect(theme.bodyStyle, isNotNull);
      expect(theme.headingStyles.length, 6);
      expect(theme.blockSpacing, greaterThan(0));
    });
  });

  group('InlineSpanBuilder.build', () {
    late MdoraPreviewTheme theme;

    setUp(() {
      theme = MdoraPreviewTheme.dark();
    });

    test('plain text returns single span', () {
      final spans = InlineSpanBuilder.build('Hello world', theme);
      expect(spans, hasLength(1));
      expect((spans.first as TextSpan).text, 'Hello world');
    });

    test('bold text is styled', () {
      final spans = InlineSpanBuilder.build('Hello **bold** world', theme);
      // ["Hello ", bold("bold"), " world"]
      expect(spans.length, greaterThanOrEqualTo(3));
      final bold = spans[1] as TextSpan;
      expect(bold.text, 'bold');
      expect(bold.style?.fontWeight, FontWeight.bold);
    });

    test('italic text is styled', () {
      final spans = InlineSpanBuilder.build('Hello *italic* world', theme);
      expect(spans.length, greaterThanOrEqualTo(3));
      final italic = spans[1] as TextSpan;
      expect(italic.text, 'italic');
      expect(italic.style?.fontStyle, FontStyle.italic);
    });

    test('inline code is styled', () {
      final spans = InlineSpanBuilder.build('Hello `code` world', theme);
      expect(spans.length, greaterThanOrEqualTo(3));
      final code = spans[1] as TextSpan;
      expect(code.text, 'code');
    });

    test('strikethrough text is styled', () {
      final spans = InlineSpanBuilder.build('Hello ~~strike~~ world', theme);
      expect(spans.length, greaterThanOrEqualTo(3));
      final strike = spans[1] as TextSpan;
      expect(strike.text, 'strike');
      expect(strike.style?.decoration, TextDecoration.lineThrough);
    });

    test('link is parsed', () {
      String? tappedUrl;
      final spans = InlineSpanBuilder.build(
        'Click [here](https://example.com) now',
        theme,
        onLinkTap: (url) => tappedUrl = url,
      );
      expect(spans.length, greaterThanOrEqualTo(3));
      final link = spans[1] as TextSpan;
      expect(link.text, 'here');
      // Simulate tap.
      (link.recognizer as TapGestureRecognizer?)?.onTap?.call();
      expect(tappedUrl, 'https://example.com');
    });

    test('WikiLink is parsed', () {
      String? tappedTarget;
      final spans = InlineSpanBuilder.build(
        'See [[my-page|My Page]] for details',
        theme,
        onWikiLinkTap: (target) => tappedTarget = target,
      );
      // Should contain a wiki link span.
      final wikiSpan = spans.whereType<TextSpan>().firstWhere(
        (s) => s.text == 'My Page',
        orElse: () => const TextSpan(),
      );
      expect(wikiSpan.text, 'My Page');
      (wikiSpan.recognizer as TapGestureRecognizer?)?.onTap?.call();
      expect(tappedTarget, 'my-page');
    });

    test('bold+italic text is styled', () {
      final spans = InlineSpanBuilder.build('Hello ***both*** world', theme);
      expect(spans.length, greaterThanOrEqualTo(3));
      final both = spans[1] as TextSpan;
      expect(both.text, 'both');
      expect(both.style?.fontWeight, FontWeight.bold);
      expect(both.style?.fontStyle, FontStyle.italic);
    });

    test('image with non-http URL is rendered as text placeholder', () {
      final spans = InlineSpanBuilder.build('An image ![alt](url) here', theme);
      final imageSpan = spans.whereType<TextSpan>().firstWhere(
        (s) => s.text == '[alt]',
        orElse: () => const TextSpan(),
      );
      expect(imageSpan.text, '[alt]');
    });

    test('image with http URL produces WidgetSpan', () {
      final spans = InlineSpanBuilder.build(
        '![photo](https://example.com/img.png)',
        theme,
      );
      expect(spans.whereType<WidgetSpan>(), isNotEmpty);
    });

    test('empty text returns empty list', () {
      final spans = InlineSpanBuilder.build('', theme);
      expect(spans, isEmpty);
    });
  });

  group('InlineSpanBuilder.buildTextSpan', () {
    test('joins multi-line text', () {
      final theme = MdoraPreviewTheme.dark();
      final span = InlineSpanBuilder.buildTextSpan(['Line 1', 'Line 2'], theme);
      expect(span, isA<TextSpan>());
      expect(span.children, isNotNull);
    });
  });
}
