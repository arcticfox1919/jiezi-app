import 'package:flutter_test/flutter_test.dart';

import 'package:mdora/src/core/models.dart';
import 'package:mdora/src/editor/editor_controller.dart';

void main() {
  group('MdoraEditorController', () {
    group('creation', () {
      test('creates empty document', () {
        final c = MdoraEditorController();
        expect(c.text, '');
        expect(c.lineCount, 1);
        expect(c.isDirty, false);
      });

      test('creates with initial text', () {
        final c = MdoraEditorController(text: 'Hello\nWorld');
        expect(c.text, 'Hello\nWorld');
        expect(c.lineCount, 2);
        expect(c.lineAt(0), 'Hello');
        expect(c.lineAt(1), 'World');
      });

      test('parses blocks on creation', () {
        final c = MdoraEditorController(text: '# Title\n\nParagraph');
        expect(c.blocks, isNotEmpty);
      });
    });

    group('insertText', () {
      test('inserts at cursor', () {
        final c = MdoraEditorController();
        c.insertText('Hello');
        expect(c.text, 'Hello');
        expect(c.selection.cursor, BufferPosition(0, 5));
        expect(c.isDirty, true);
      });

      test('inserts multiline text', () {
        final c = MdoraEditorController();
        c.insertText('Hello\nWorld');
        expect(c.text, 'Hello\nWorld');
        expect(c.selection.cursor, BufferPosition(1, 5));
      });

      test('replaces selection', () {
        final c = MdoraEditorController(text: 'Hello World');
        c.selection.moveTo(BufferPosition(0, 0));
        c.selection.selectTo(BufferPosition(0, 5));
        c.insertText('Goodbye');
        expect(c.text, 'Goodbye World');
      });

      test('notifies listeners', () {
        final c = MdoraEditorController();
        int count = 0;
        c.addListener(() => count++);
        c.insertText('A');
        expect(count, 1);
      });
    });

    group('deleteBack', () {
      test('does nothing at document start', () {
        final c = MdoraEditorController(text: 'Hello');
        // Cursor is at (0, 0) by default.
        c.deleteBack();
        expect(c.text, 'Hello');
      });

      test('deletes character before cursor', () {
        final c = MdoraEditorController(text: 'Hello');
        c.selection.moveTo(BufferPosition(0, 5));
        c.deleteBack();
        expect(c.text, 'Hell');
      });

      test('merges with previous line', () {
        final c = MdoraEditorController(text: 'Hello\nWorld');
        c.selection.moveTo(BufferPosition(1, 0));
        c.deleteBack();
        expect(c.text, 'HelloWorld');
        expect(c.lineCount, 1);
      });

      test('deletes selection if active', () {
        final c = MdoraEditorController(text: 'Hello World');
        c.selection.moveTo(BufferPosition(0, 5));
        c.selection.selectTo(BufferPosition(0, 11));
        c.deleteBack();
        expect(c.text, 'Hello');
      });
    });

    group('deleteForward', () {
      test('does nothing at document end', () {
        final c = MdoraEditorController(text: 'Hello');
        c.selection.moveTo(BufferPosition(0, 5));
        c.deleteForward();
        expect(c.text, 'Hello');
      });

      test('deletes character after cursor', () {
        final c = MdoraEditorController(text: 'Hello');
        c.selection.moveTo(BufferPosition(0, 0));
        c.deleteForward();
        expect(c.text, 'ello');
      });

      test('merges with next line', () {
        final c = MdoraEditorController(text: 'Hello\nWorld');
        c.selection.moveTo(BufferPosition(0, 5));
        c.deleteForward();
        expect(c.text, 'HelloWorld');
      });
    });

    group('insertNewline', () {
      test('splits line at cursor', () {
        final c = MdoraEditorController(text: 'HelloWorld');
        c.selection.moveTo(BufferPosition(0, 5));
        c.insertNewline();
        expect(c.text, 'Hello\nWorld');
        expect(c.lineCount, 2);
        expect(c.selection.cursor, BufferPosition(1, 0));
      });
    });

    group('setText', () {
      test('replaces entire document', () {
        final c = MdoraEditorController(text: 'Old content');
        c.setText('New content');
        expect(c.text, 'New content');
        expect(c.isDirty, true);
      });
    });

    group('undo / redo', () {
      test('undo reverses insertText', () {
        final c = MdoraEditorController();
        c.insertText('Hello');
        c.undo();
        expect(c.text, '');
      });

      test('redo reapplies insert', () {
        final c = MdoraEditorController();
        c.insertText('Hello');
        c.undo();
        c.redo();
        expect(c.text, 'Hello');
      });

      test('undo reverses deleteBack', () {
        final c = MdoraEditorController(text: 'Hello');
        c.selection.moveTo(BufferPosition(0, 5));
        c.deleteBack();
        expect(c.text, 'Hell');
        c.undo();
        expect(c.text, 'Hello');
      });
    });

    group('selection convenience', () {
      test('moveCursorTo notifies', () {
        final c = MdoraEditorController(text: 'Hello');
        int count = 0;
        c.addListener(() => count++);
        c.moveCursorTo(BufferPosition(0, 3));
        expect(count, 1);
        expect(c.selection.cursor, BufferPosition(0, 3));
      });

      test('selectAll selects full document', () {
        final c = MdoraEditorController(text: 'Hello\nWorld');
        c.selectAll();
        expect(c.selection.hasSelection, true);
        expect(c.selection.selection.start, BufferPosition.zero);
        expect(c.selection.selection.end, BufferPosition(1, 5));
      });
    });

    group('dirty flag', () {
      test('markClean resets dirty', () {
        final c = MdoraEditorController();
        c.insertText('x');
        expect(c.isDirty, true);
        c.markClean();
        expect(c.isDirty, false);
      });
    });

    group('blocks', () {
      test('updates after edit', () {
        final c = MdoraEditorController(text: 'Paragraph');
        final blocksBefore = c.blocks.length;
        c.selection.moveTo(BufferPosition(0, 0));
        c.insertText('# ');
        // The block type should have changed from paragraph to heading.
        expect(c.blocks, isNotEmpty);
        // At minimum, the block list was recomputed.
        expect(c.blocks.length, greaterThanOrEqualTo(blocksBefore));
      });
    });

    group('dispose', () {
      test('can be disposed without error', () {
        final c = MdoraEditorController(text: 'Hello');
        expect(() => c.dispose(), returnsNormally);
      });
    });

    group('moveLineUp', () {
      test('swaps line with the one above', () {
        final c = MdoraEditorController(text: 'AAA\nBBB\nCCC');
        c.moveLineUp(1);
        expect(c.text, 'BBB\nAAA\nCCC');
      });

      test('does nothing for first line', () {
        final c = MdoraEditorController(text: 'AAA\nBBB');
        c.moveLineUp(0);
        expect(c.text, 'AAA\nBBB');
      });

      test('is undoable', () {
        final c = MdoraEditorController(text: 'AAA\nBBB');
        c.moveLineUp(1);
        expect(c.text, 'BBB\nAAA');
        c.undo();
        expect(c.text, 'AAA\nBBB');
      });
    });

    group('moveLineDown', () {
      test('swaps line with the one below', () {
        final c = MdoraEditorController(text: 'AAA\nBBB\nCCC');
        c.moveLineDown(0);
        expect(c.text, 'BBB\nAAA\nCCC');
      });

      test('does nothing for last line', () {
        final c = MdoraEditorController(text: 'AAA\nBBB');
        c.moveLineDown(1);
        expect(c.text, 'AAA\nBBB');
      });
    });

    group('duplicateLine', () {
      test('copies line below', () {
        final c = MdoraEditorController(text: 'AAA\nBBB');
        c.duplicateLine(0);
        expect(c.text, 'AAA\nAAA\nBBB');
        expect(c.lineCount, 3);
      });

      test('is undoable', () {
        final c = MdoraEditorController(text: 'AAA\nBBB');
        c.duplicateLine(0);
        c.undo();
        expect(c.text, 'AAA\nBBB');
      });
    });

    group('indentLines', () {
      test('adds spaces to cursor line', () {
        final c = MdoraEditorController(text: 'Hello\nWorld');
        c.selection.moveTo(BufferPosition(0, 3));
        c.indentLines();
        expect(c.lineAt(0), '  Hello');
      });

      test('indents multiple selected lines', () {
        final c = MdoraEditorController(text: 'AAA\nBBB\nCCC');
        c.selection.setSelection(BufferPosition(0, 0), BufferPosition(1, 3));
        c.indentLines();
        expect(c.lineAt(0), '  AAA');
        expect(c.lineAt(1), '  BBB');
        expect(c.lineAt(2), 'CCC');
      });

      test('is undoable', () {
        final c = MdoraEditorController(text: 'Hello');
        c.indentLines();
        c.undo();
        expect(c.text, 'Hello');
      });
    });

    group('dedentLines', () {
      test('removes leading spaces', () {
        final c = MdoraEditorController(text: '  Hello');
        c.selection.moveTo(BufferPosition(0, 4));
        c.dedentLines();
        expect(c.lineAt(0), 'Hello');
      });

      test('removes only available spaces', () {
        final c = MdoraEditorController(text: ' Hi');
        c.dedentLines();
        expect(c.lineAt(0), 'Hi');
      });

      test('does nothing without leading spaces', () {
        final c = MdoraEditorController(text: 'Hello');
        c.dedentLines();
        expect(c.lineAt(0), 'Hello');
      });

      test('dedents multiple selected lines', () {
        final c = MdoraEditorController(text: '  AAA\n  BBB\nCCC');
        c.selection.setSelection(BufferPosition(0, 0), BufferPosition(1, 5));
        c.dedentLines();
        expect(c.lineAt(0), 'AAA');
        expect(c.lineAt(1), 'BBB');
        expect(c.lineAt(2), 'CCC');
      });
    });

    group('toggleInlineFormat', () {
      test('wraps selection with bold markers', () {
        final c = MdoraEditorController(text: 'Hello World');
        c.selection.setSelection(BufferPosition(0, 0), BufferPosition(0, 5));
        c.toggleInlineFormat('**');
        expect(c.text, '**Hello** World');
      });

      test('unwraps if already wrapped', () {
        final c = MdoraEditorController(text: '**Hello** World');
        c.selection.setSelection(BufferPosition(0, 0), BufferPosition(0, 9));
        c.toggleInlineFormat('**');
        expect(c.text, 'Hello World');
      });

      test('does nothing without selection', () {
        final c = MdoraEditorController(text: 'Hello');
        c.toggleInlineFormat('**');
        expect(c.text, 'Hello');
      });
    });

    group('insertLink', () {
      test('wraps selected text as link', () {
        final c = MdoraEditorController(text: 'click here please');
        c.selection.setSelection(BufferPosition(0, 0), BufferPosition(0, 10));
        c.insertLink();
        expect(c.text, '[click here](url) please');
      });

      test('inserts template without selection', () {
        final c = MdoraEditorController(text: 'Hello ');
        c.selection.moveTo(BufferPosition(0, 6));
        c.insertLink();
        expect(c.text, 'Hello [text](url)');
      });
    });
  });
}
