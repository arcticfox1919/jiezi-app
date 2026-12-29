import 'package:mdora/src/core/line_buffer.dart';
import 'package:mdora/src/core/models.dart';
import 'package:mdora/src/editor/undo_redo_manager.dart';
import 'package:test/test.dart';

void main() {
  late LineBuffer buffer;
  late UndoRedoManager undo;

  setUp(() {
    buffer = LineBuffer.fromText('Hello');
    undo = UndoRedoManager(buffer);
  });

  group('UndoRedoManager basic', () {
    test('initially cannot undo or redo', () {
      expect(undo.canUndo, isFalse);
      expect(undo.canRedo, isFalse);
    });

    test('undo returns null when empty', () {
      expect(undo.undo(), isNull);
    });

    test('redo returns null when empty', () {
      expect(undo.redo(), isNull);
    });
  });

  group('UndoRedoManager single operation', () {
    test('undo reverses an insert', () {
      // Simulate inserting " World" at position (0, 5).
      buffer.insert(const BufferPosition(0, 5), ' World');
      expect(buffer.text, 'Hello World');

      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 11),
          ),
          insertedText: ' World',
        ),
      );

      expect(undo.canUndo, isTrue);

      final cursorPos = undo.undo();
      expect(buffer.text, 'Hello');
      expect(cursorPos, const BufferPosition(0, 5));
      expect(undo.canRedo, isTrue);
    });

    test('redo re-applies the operation', () {
      buffer.insert(const BufferPosition(0, 5), '!');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: '!',
        ),
      );

      undo.undo();
      expect(buffer.text, 'Hello');

      final cursorPos = undo.redo();
      expect(buffer.text, 'Hello!');
      expect(cursorPos, const BufferPosition(0, 6));
    });
  });

  group('UndoRedoManager deletion undo', () {
    test('undo reverses a deletion', () {
      // Delete "llo" from "Hello" → "He".
      buffer.delete(
        BufferRange(const BufferPosition(0, 2), const BufferPosition(0, 5)),
      );

      undo.record(
        EditOperation(
          oldRange: BufferRange(
            const BufferPosition(0, 2),
            const BufferPosition(0, 5),
          ),
          removedText: 'llo',
          newRange: BufferRange.collapsed(const BufferPosition(0, 2)),
          insertedText: '',
        ),
      );

      expect(buffer.text, 'He');

      undo.undo();
      expect(buffer.text, 'Hello');
    });
  });

  group('UndoRedoManager merge', () {
    test('consecutive single-char inserts within duration are merged', () {
      final now = DateTime.now();

      // Type "a", "b", "c" quickly.
      buffer.insert(const BufferPosition(0, 5), 'a');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'a',
          timestamp: now,
        ),
      );

      buffer.insert(const BufferPosition(0, 6), 'b');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 6)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 6),
            const BufferPosition(0, 7),
          ),
          insertedText: 'b',
          timestamp: now.add(const Duration(milliseconds: 100)),
        ),
      );

      buffer.insert(const BufferPosition(0, 7), 'c');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 7)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 7),
            const BufferPosition(0, 8),
          ),
          insertedText: 'c',
          timestamp: now.add(const Duration(milliseconds: 200)),
        ),
      );

      expect(buffer.text, 'Helloabc');
      // All three should be merged into one operation.
      undo.undo();
      expect(buffer.text, 'Hello');
    });

    test('inserts separated by > 300ms are NOT merged', () {
      final now = DateTime.now();

      buffer.insert(const BufferPosition(0, 5), 'a');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'a',
          timestamp: now,
        ),
      );

      buffer.insert(const BufferPosition(0, 6), 'b');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 6)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 6),
            const BufferPosition(0, 7),
          ),
          insertedText: 'b',
          timestamp: now.add(const Duration(milliseconds: 500)),
        ),
      );

      expect(buffer.text, 'Helloab');
      undo.undo();
      expect(buffer.text, 'Helloa'); // Only 'b' undone.
    });

    test('newline breaks merge', () {
      final now = DateTime.now();

      buffer.insert(const BufferPosition(0, 5), 'a');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'a',
          timestamp: now,
        ),
      );

      buffer.insert(const BufferPosition(0, 6), '\n');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 6)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 6),
            const BufferPosition(1, 0),
          ),
          insertedText: '\n',
          timestamp: now.add(const Duration(milliseconds: 50)),
        ),
      );

      // Newline should not merge.
      expect(undo.canUndo, isTrue);
      undo.undo();
      expect(buffer.text, 'Helloa'); // Only newline undone.
    });
  });

  group('UndoRedoManager redo cleared on new edit', () {
    test('new edit after undo clears redo stack', () {
      buffer.insert(const BufferPosition(0, 5), 'X');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'X',
        ),
      );

      undo.undo();
      expect(undo.canRedo, isTrue);

      // New edit discards redo.
      buffer.insert(const BufferPosition(0, 5), 'Y');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'Y',
        ),
      );

      expect(undo.canRedo, isFalse);
    });
  });

  group('UndoRedoManager multiple undo/redo', () {
    test('undo then redo multiple operations', () {
      buffer.insert(const BufferPosition(0, 5), 'A');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'A',
          timestamp: DateTime.now(),
        ),
      );

      buffer.insert(const BufferPosition(0, 6), '\nB');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 6)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 6),
            const BufferPosition(1, 1),
          ),
          insertedText: '\nB',
          timestamp: DateTime.now().add(const Duration(seconds: 1)),
        ),
      );

      expect(buffer.text, 'HelloA\nB');

      undo.undo(); // Undo "\nB"
      expect(buffer.text, 'HelloA');

      undo.undo(); // Undo "A"
      expect(buffer.text, 'Hello');

      undo.redo(); // Redo "A"
      expect(buffer.text, 'HelloA');

      undo.redo(); // Redo "\nB"
      expect(buffer.text, 'HelloA\nB');
    });
  });

  group('UndoRedoManager clear', () {
    test('clear empties both stacks', () {
      buffer.insert(const BufferPosition(0, 5), 'X');
      undo.record(
        EditOperation(
          oldRange: BufferRange.collapsed(const BufferPosition(0, 5)),
          removedText: '',
          newRange: BufferRange(
            const BufferPosition(0, 5),
            const BufferPosition(0, 6),
          ),
          insertedText: 'X',
        ),
      );

      undo.clear();
      expect(undo.canUndo, isFalse);
      expect(undo.canRedo, isFalse);
    });
  });
}
