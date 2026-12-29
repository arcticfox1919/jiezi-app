import 'package:mdora/src/core/line_buffer.dart';
import 'package:mdora/src/core/models.dart';
import 'package:test/test.dart';

void main() {
  group('LineBuffer creation', () {
    test('fromText with empty string yields one empty line', () {
      final buf = LineBuffer.fromText('');
      expect(buf.lineCount, 1);
      expect(buf.lineAt(0), '');
    });

    test('fromText splits on newlines', () {
      final buf = LineBuffer.fromText('hello\nworld');
      expect(buf.lineCount, 2);
      expect(buf.lineAt(0), 'hello');
      expect(buf.lineAt(1), 'world');
    });

    test('fromText with trailing newline does not add extra empty line', () {
      final buf = LineBuffer.fromText('hello\nworld\n');
      expect(buf.lineCount, 2);
    });

    test('fromLines copies the list', () {
      final lines = ['a', 'b', 'c'];
      final buf = LineBuffer.fromLines(lines);
      lines[0] = 'x';
      expect(buf.lineAt(0), 'a');
    });

    test('fromLines with empty list yields one empty line', () {
      final buf = LineBuffer.fromLines([]);
      expect(buf.lineCount, 1);
      expect(buf.lineAt(0), '');
    });

    test('empty factory creates one empty line', () {
      final buf = LineBuffer.empty();
      expect(buf.lineCount, 1);
      expect(buf.lineAt(0), '');
      expect(buf.text, '');
    });
  });

  group('LineBuffer read API', () {
    test('text round-trips', () {
      const src = 'line1\nline2\nline3';
      final buf = LineBuffer.fromText(src);
      expect(buf.text, src);
    });

    test('length includes newline separators', () {
      final buf = LineBuffer.fromText('ab\ncd\nef');
      // "ab" + "\n" + "cd" + "\n" + "ef" = 2+1+2+1+2 = 8
      expect(buf.length, 8);
    });

    test('lineLength returns character count', () {
      final buf = LineBuffer.fromText('hello\nhi');
      expect(buf.lineLength(0), 5);
      expect(buf.lineLength(1), 2);
    });

    test('textInRange same line', () {
      final buf = LineBuffer.fromText('hello world');
      final range = BufferRange(
        const BufferPosition(0, 6),
        const BufferPosition(0, 11),
      );
      expect(buf.textInRange(range), 'world');
    });

    test('textInRange multi-line', () {
      final buf = LineBuffer.fromText('aaa\nbbb\nccc');
      final range = BufferRange(
        const BufferPosition(0, 1),
        const BufferPosition(2, 2),
      );
      expect(buf.textInRange(range), 'aa\nbbb\ncc');
    });

    test('textInRange collapsed returns empty', () {
      final buf = LineBuffer.fromText('hello');
      final range = BufferRange.collapsed(const BufferPosition(0, 3));
      expect(buf.textInRange(range), '');
    });

    test('clamp caps overflows', () {
      final buf = LineBuffer.fromText('abc\ndef');
      expect(buf.clamp(const BufferPosition(5, 0)), const BufferPosition(1, 0));
      expect(
        buf.clamp(const BufferPosition(0, 100)),
        const BufferPosition(0, 3),
      );
      expect(
        buf.clamp(const BufferPosition(-1, -1)),
        const BufferPosition(0, 0),
      );
    });

    test('endPosition matches last line end', () {
      final buf = LineBuffer.fromText('abc\nde');
      expect(buf.endPosition, const BufferPosition(1, 2));
    });
  });

  group('LineBuffer insert', () {
    test('insert at beginning of first line', () {
      final buf = LineBuffer.fromText('hello');
      buf.insert(const BufferPosition(0, 0), 'X');
      expect(buf.text, 'Xhello');
    });

    test('insert in the middle of a line', () {
      final buf = LineBuffer.fromText('hello');
      buf.insert(const BufferPosition(0, 2), '!!');
      expect(buf.text, 'he!!llo');
    });

    test('insert at end of line', () {
      final buf = LineBuffer.fromText('hello');
      buf.insert(const BufferPosition(0, 5), ' world');
      expect(buf.text, 'hello world');
    });

    test('insert newline splits the line', () {
      final buf = LineBuffer.fromText('hello');
      buf.insert(const BufferPosition(0, 2), '\n');
      expect(buf.lineCount, 2);
      expect(buf.lineAt(0), 'he');
      expect(buf.lineAt(1), 'llo');
    });

    test('insert multi-line text', () {
      final buf = LineBuffer.fromText('abc');
      buf.insert(const BufferPosition(0, 1), 'X\nY\nZ');
      expect(buf.lineCount, 3);
      expect(buf.lineAt(0), 'aX');
      expect(buf.lineAt(1), 'Y');
      expect(buf.lineAt(2), 'Zbc');
    });
  });

  group('LineBuffer delete', () {
    test('delete within a single line', () {
      final buf = LineBuffer.fromText('hello world');
      buf.delete(
        BufferRange(const BufferPosition(0, 5), const BufferPosition(0, 11)),
      );
      expect(buf.text, 'hello');
    });

    test('delete across lines merges them', () {
      final buf = LineBuffer.fromText('abc\ndef\nghi');
      buf.delete(
        BufferRange(const BufferPosition(0, 2), const BufferPosition(2, 1)),
      );
      expect(buf.lineCount, 1);
      expect(buf.lineAt(0), 'abhi');
    });

    test('delete entire line by spanning newline', () {
      final buf = LineBuffer.fromText('aaa\nbbb\nccc');
      buf.delete(
        BufferRange(const BufferPosition(0, 3), const BufferPosition(1, 3)),
      );
      expect(buf.lineCount, 2);
      expect(buf.lineAt(0), 'aaa');
      expect(buf.lineAt(1), 'ccc');
    });
  });

  group('LineBuffer replaceRange', () {
    test('replace single line text', () {
      final buf = LineBuffer.fromText('hello world');
      buf.replaceRange(
        BufferRange(const BufferPosition(0, 6), const BufferPosition(0, 11)),
        'dart',
      );
      expect(buf.text, 'hello dart');
    });

    test('replace multi-line range with single line', () {
      final buf = LineBuffer.fromText('aaa\nbbb\nccc');
      buf.replaceRange(
        BufferRange(const BufferPosition(0, 1), const BufferPosition(2, 2)),
        'X',
      );
      expect(buf.lineCount, 1);
      expect(buf.text, 'aXc');
    });

    test('replace single line with multi-line text', () {
      final buf = LineBuffer.fromText('abc');
      buf.replaceRange(
        BufferRange(const BufferPosition(0, 1), const BufferPosition(0, 2)),
        'X\nY',
      );
      expect(buf.lineCount, 2);
      expect(buf.lineAt(0), 'aX');
      expect(buf.lineAt(1), 'Yc');
    });
  });

  group('LineBuffer replaceLine', () {
    test('replaces a single line', () {
      final buf = LineBuffer.fromText('aaa\nbbb\nccc');
      buf.replaceLine(1, 'XXX');
      expect(buf.lineAt(1), 'XXX');
      expect(buf.lineCount, 3);
    });
  });

  group('LineBuffer setText', () {
    test('replaces all content', () {
      final buf = LineBuffer.fromText('old\ndata');
      buf.setText('new text');
      expect(buf.lineCount, 1);
      expect(buf.text, 'new text');
    });

    test('setText with empty string yields one empty line', () {
      final buf = LineBuffer.fromText('abc');
      buf.setText('');
      expect(buf.lineCount, 1);
      expect(buf.lineAt(0), '');
    });
  });

  group('LineBuffer listeners', () {
    test('listener is notified on insert', () {
      final buf = LineBuffer.fromText('hello');
      BufferChange? received;
      buf.addListener((change) => received = change);
      buf.insert(const BufferPosition(0, 5), '!');
      expect(received, isNotNull);
      expect(received!.oldRange.isCollapsed, isTrue);
      expect(received!.newRange.end, const BufferPosition(0, 6));
    });

    test('removed listener is not called', () {
      final buf = LineBuffer.fromText('hello');
      int callCount = 0;
      void listener(BufferChange _) => callCount++;
      buf.addListener(listener);
      buf.insert(const BufferPosition(0, 0), 'a');
      expect(callCount, 1);
      buf.removeListener(listener);
      buf.insert(const BufferPosition(0, 0), 'b');
      expect(callCount, 1);
    });

    test('listener receives correct range on multi-line insert', () {
      final buf = LineBuffer.fromText('abc');
      BufferChange? received;
      buf.addListener((change) => received = change);
      buf.insert(const BufferPosition(0, 1), 'X\nY');
      expect(received!.newRange.start, const BufferPosition(0, 1));
      expect(received!.newRange.end, const BufferPosition(1, 1));
    });
  });
}
