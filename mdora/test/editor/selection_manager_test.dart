import 'package:mdora/src/core/line_buffer.dart';
import 'package:mdora/src/core/models.dart';
import 'package:mdora/src/editor/selection_manager.dart';
import 'package:test/test.dart';

void main() {
  late LineBuffer buffer;
  late SelectionManager sel;

  setUp(() {
    buffer = LineBuffer.fromText('Hello world\nFoo bar\nBaz');
    sel = SelectionManager(buffer);
  });

  group('SelectionManager initial state', () {
    test('starts at origin with no selection', () {
      expect(sel.cursor, BufferPosition.zero);
      expect(sel.anchor, BufferPosition.zero);
      expect(sel.hasSelection, isFalse);
    });
  });

  group('moveTo', () {
    test('places cursor and collapses selection', () {
      sel.moveTo(const BufferPosition(1, 3));
      expect(sel.cursor, const BufferPosition(1, 3));
      expect(sel.hasSelection, isFalse);
    });

    test('clamps out-of-bounds position', () {
      sel.moveTo(const BufferPosition(99, 99));
      expect(sel.cursor, const BufferPosition(2, 3)); // last line "Baz"
    });
  });

  group('selectTo', () {
    test('extends selection from anchor', () {
      sel.moveTo(const BufferPosition(0, 0));
      sel.selectTo(const BufferPosition(0, 5));
      expect(sel.hasSelection, isTrue);
      expect(sel.selection.start, const BufferPosition(0, 0));
      expect(sel.selection.end, const BufferPosition(0, 5));
    });
  });

  group('character movement', () {
    test('moveRight advances within line', () {
      sel.moveTo(const BufferPosition(0, 0));
      sel.moveRight();
      expect(sel.cursor, const BufferPosition(0, 1));
      expect(sel.hasSelection, isFalse);
    });

    test('moveRight wraps to next line', () {
      sel.moveTo(const BufferPosition(0, 11)); // end of "Hello world"
      sel.moveRight();
      expect(sel.cursor, const BufferPosition(1, 0));
    });

    test('moveRight at end of document stays', () {
      sel.moveTo(const BufferPosition(2, 3));
      sel.moveRight();
      expect(sel.cursor, const BufferPosition(2, 3));
    });

    test('moveLeft moves back within line', () {
      sel.moveTo(const BufferPosition(0, 5));
      sel.moveLeft();
      expect(sel.cursor, const BufferPosition(0, 4));
    });

    test('moveLeft wraps to previous line', () {
      sel.moveTo(const BufferPosition(1, 0));
      sel.moveLeft();
      expect(sel.cursor, const BufferPosition(0, 11));
    });

    test('moveLeft at start of document stays', () {
      sel.moveTo(BufferPosition.zero);
      sel.moveLeft();
      expect(sel.cursor, BufferPosition.zero);
    });

    test('moveRight with extend creates selection', () {
      sel.moveTo(const BufferPosition(0, 2));
      sel.moveRight(extend: true);
      sel.moveRight(extend: true);
      expect(sel.hasSelection, isTrue);
      expect(sel.anchor, const BufferPosition(0, 2));
      expect(sel.cursor, const BufferPosition(0, 4));
    });
  });

  group('line movement', () {
    test('moveUp moves to previous line', () {
      sel.moveTo(const BufferPosition(1, 3));
      sel.moveUp();
      expect(sel.cursor.line, 0);
      expect(sel.cursor.column, 3);
    });

    test('moveUp preserves preferred column', () {
      // "Baz" has 3 chars, "Foo bar" has 7 — cursor at col 3 should stay 3
      sel.moveTo(const BufferPosition(2, 3));
      sel.moveUp();
      expect(sel.cursor, const BufferPosition(1, 3));
      sel.moveUp();
      expect(sel.cursor, const BufferPosition(0, 3));
    });

    test('moveUp clamps to shorter line', () {
      // Start at end of long line, move up to short line.
      final buf = LineBuffer.fromText('a\nlong line');
      final s = SelectionManager(buf);
      s.moveTo(const BufferPosition(1, 9));
      s.moveUp();
      expect(s.cursor, const BufferPosition(0, 1)); // "a" is only 1 char
    });

    test('moveUp at line 0 goes to column 0', () {
      sel.moveTo(const BufferPosition(0, 5));
      sel.moveUp();
      expect(sel.cursor, const BufferPosition(0, 0));
    });

    test('moveDown moves to next line', () {
      sel.moveTo(const BufferPosition(0, 3));
      sel.moveDown();
      expect(sel.cursor.line, 1);
      expect(sel.cursor.column, 3);
    });

    test('moveDown at last line goes to line end', () {
      sel.moveTo(const BufferPosition(2, 0));
      sel.moveDown();
      expect(sel.cursor, const BufferPosition(2, 3));
    });

    test('moveToLineStart and moveToLineEnd', () {
      sel.moveTo(const BufferPosition(0, 5));
      sel.moveToLineStart();
      expect(sel.cursor, const BufferPosition(0, 0));
      sel.moveToLineEnd();
      expect(sel.cursor, const BufferPosition(0, 11));
    });
  });

  group('word movement', () {
    test('moveWordRight skips to next word boundary', () {
      sel.moveTo(const BufferPosition(0, 0)); // "Hello world"
      sel.moveWordRight();
      // Should skip "Hello" + space → position 6
      expect(sel.cursor, const BufferPosition(0, 6));
    });

    test('moveWordLeft skips to previous word boundary', () {
      sel.moveTo(const BufferPosition(0, 11)); // end of "Hello world"
      sel.moveWordLeft();
      // Should skip back past "world" → position 6
      expect(sel.cursor, const BufferPosition(0, 6));
    });

    test('moveWordRight wraps to next line at end', () {
      sel.moveTo(const BufferPosition(0, 11));
      sel.moveWordRight();
      expect(sel.cursor, const BufferPosition(1, 0));
    });

    test('moveWordLeft wraps to previous line at start', () {
      sel.moveTo(const BufferPosition(1, 0));
      sel.moveWordLeft();
      expect(sel.cursor, const BufferPosition(0, 11));
    });
  });

  group('selectWordAt', () {
    test('selects the word under the position', () {
      sel.selectWordAt(const BufferPosition(0, 2)); // inside "Hello"
      expect(sel.anchor, const BufferPosition(0, 0));
      // End of "Hello" + trailing space.
      expect(sel.cursor.column, greaterThanOrEqualTo(5));
    });
  });

  group('selectLine', () {
    test('selects entire line', () {
      sel.selectLine(0);
      expect(sel.anchor, const BufferPosition(0, 0));
      expect(sel.cursor, const BufferPosition(0, 11));
      expect(sel.hasSelection, isTrue);
    });

    test('clamps out-of-bounds line', () {
      sel.selectLine(99);
      expect(sel.anchor.line, 2);
    });
  });

  group('document movement', () {
    test('moveToDocStart', () {
      sel.moveTo(const BufferPosition(2, 2));
      sel.moveToDocStart();
      expect(sel.cursor, BufferPosition.zero);
    });

    test('moveToDocEnd', () {
      sel.moveTo(BufferPosition.zero);
      sel.moveToDocEnd();
      expect(sel.cursor, const BufferPosition(2, 3));
    });

    test('selectAll selects entire document', () {
      sel.selectAll();
      expect(sel.anchor, BufferPosition.zero);
      expect(sel.cursor, buffer.endPosition);
      expect(sel.hasSelection, isTrue);
    });
  });

  group('collapse', () {
    test('collapse removes selection', () {
      sel.setSelection(const BufferPosition(0, 0), const BufferPosition(1, 5));
      expect(sel.hasSelection, isTrue);
      sel.collapse();
      expect(sel.hasSelection, isFalse);
      expect(sel.cursor, const BufferPosition(1, 5));
    });

    test('collapseToStart moves to selection start', () {
      sel.setSelection(const BufferPosition(1, 5), const BufferPosition(0, 2));
      sel.collapseToStart();
      expect(sel.cursor, const BufferPosition(0, 2));
      expect(sel.hasSelection, isFalse);
    });

    test('collapseToEnd moves to selection end', () {
      sel.setSelection(const BufferPosition(0, 2), const BufferPosition(1, 5));
      sel.collapseToEnd();
      expect(sel.cursor, const BufferPosition(1, 5));
      expect(sel.hasSelection, isFalse);
    });
  });

  group('afterEdit', () {
    test('places cursor at end of new range', () {
      final change = BufferChange(
        oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
        newRange: BufferRange(
          const BufferPosition(0, 5),
          const BufferPosition(0, 10),
        ),
      );
      sel.afterEdit(change);
      expect(sel.cursor, const BufferPosition(0, 10));
      expect(sel.hasSelection, isFalse);
    });
  });
}
