import 'package:flutter_test/flutter_test.dart';

import 'package:mdora/src/core/models.dart';
import 'package:mdora/src/editor/editor_controller.dart';
import 'package:mdora/src/editor/input_handler.dart';

void main() {
  group('InputHandler', () {
    group('handleCharacterInput auto-pair', () {
      test('auto-pairs opening bracket', () {
        final c = MdoraEditorController(text: 'hello');
        final h = InputHandler(c);
        c.selection.moveTo(BufferPosition(0, 5));
        final handled = h.handleCharacterInput('(');
        expect(handled, true);
        expect(c.text, 'hello()');
        // Cursor should be between the pair.
        expect(c.selection.cursor, BufferPosition(0, 6));
      });

      test('auto-skips closing bracket', () {
        final c = MdoraEditorController(text: 'hello()');
        final h = InputHandler(c);
        c.selection.moveTo(BufferPosition(0, 6));
        final handled = h.handleCharacterInput(')');
        expect(handled, true);
        expect(c.text, 'hello()');
        expect(c.selection.cursor, BufferPosition(0, 7));
      });

      test('disabled when autoPairEnabled is false', () {
        final c = MdoraEditorController(text: 'hello');
        final h = InputHandler(c, autoPairEnabled: false);
        c.selection.moveTo(BufferPosition(0, 5));
        final handled = h.handleCharacterInput('(');
        expect(handled, false);
      });
    });
  });
}
