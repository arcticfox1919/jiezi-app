/// Keyboard input handler for the editor.
///
/// Processes raw key events and translates them into editor commands
/// (navigation, editing, shortcuts). Auto-pairing of brackets and
/// quotes is handled here as well.
library;

import 'package:flutter/services.dart';

import '../core/models.dart';
import 'editor_controller.dart';

/// Bracket/quote pairs for auto-pairing.
const Map<String, String> _autoPairs = {
  '(': ')',
  '[': ']',
  '{': '}',
  '"': '"',
  "'": "'",
  '`': '`',
};

/// The set of closing characters for auto-skip.
final Set<String> _closingChars = _autoPairs.values.toSet();

/// Handles keyboard input for [MdoraEditorController].
///
/// Returns `true` if the event was consumed, `false` to let the
/// framework continue processing.
class InputHandler {
  final MdoraEditorController controller;

  /// Whether bracket/quote auto-pairing is enabled.
  bool autoPairEnabled;

  /// Callback invoked when the user triggers find (Ctrl+F).
  VoidCallback? onFind;

  /// Callback invoked when the user triggers find-and-replace (Ctrl+H).
  VoidCallback? onFindReplace;

  InputHandler(this.controller, {this.autoPairEnabled = true});

  /// Process a raw [KeyEvent]. Returns true if handled.
  bool handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;

    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;

    // --- Ctrl shortcuts ---
    if (ctrl && !alt) {
      return _handleCtrlShortcut(key, shift);
    }

    // --- Alt shortcuts ---
    if (alt && !ctrl) {
      if (_handleAltShortcut(key, shift)) return true;
    }

    // --- Navigation with optional Shift (extend selection) ---
    if (!ctrl && !alt) {
      if (_handleNavigation(key, shift)) return true;
    }

    return false;
  }

  /// Handle character input from the framework (called by TextInput).
  ///
  /// Returns `true` if the character was consumed with auto-pair logic;
  /// `false` means the caller should insert it normally.
  bool handleCharacterInput(String char) {
    if (!autoPairEnabled) return false;

    // Auto-skip closing character.
    if (_closingChars.contains(char)) {
      final pos = controller.selection.cursor;
      final line = controller.lineAt(pos.line);
      if (pos.column < line.length && line[pos.column] == char) {
        // Skip over the existing closing char.
        controller.selection.moveTo(BufferPosition(pos.line, pos.column + 1));
        controller.markNeedsNotify();
        return true;
      }
    }

    // Auto-pair opening character.
    if (_autoPairs.containsKey(char)) {
      final closing = _autoPairs[char]!;

      // Wrap selection with bracket/quote pair.
      if (controller.selection.hasSelection) {
        final sel = controller.selection.selection;
        final selectedText = controller.buffer.textInRange(sel);
        controller.insertText('$char$selectedText$closing');
        // Re-select the inner text (without the brackets).
        final newStart = BufferPosition(
          sel.start.line,
          sel.start.column + char.length,
        );
        final newEnd = BufferPosition(
          controller.selection.cursor.line,
          controller.selection.cursor.column - closing.length,
        );
        controller.selection.setSelection(newStart, newEnd);
        controller.markNeedsNotify();
        return true;
      }

      // For quotes, only pair if preceded by whitespace / line start /
      // opening bracket.
      if (char == closing) {
        if (!_shouldPairQuote(char)) return false;
      }
      controller.insertText('$char$closing');
      // Move cursor back between the pair.
      final pos = controller.selection.cursor;
      controller.selection.moveTo(BufferPosition(pos.line, pos.column - 1));
      controller.markNeedsNotify();
      return true;
    }

    return false;
  }

  // ---------------------------------------------------------------------------
  // Ctrl shortcuts
  // ---------------------------------------------------------------------------

  bool _handleCtrlShortcut(LogicalKeyboardKey key, bool shift) {
    if (key == LogicalKeyboardKey.keyZ) {
      if (shift) {
        controller.redo();
      } else {
        controller.undo();
      }
      return true;
    }
    if (key == LogicalKeyboardKey.keyY) {
      controller.redo();
      return true;
    }
    if (key == LogicalKeyboardKey.keyA) {
      controller.selectAll();
      return true;
    }

    // Ctrl+C — copy
    if (key == LogicalKeyboardKey.keyC) {
      _copySelection();
      return true;
    }
    // Ctrl+X — cut
    if (key == LogicalKeyboardKey.keyX) {
      _cutSelection();
      return true;
    }
    // Ctrl+V — paste
    if (key == LogicalKeyboardKey.keyV) {
      _paste();
      return true;
    }

    // Ctrl+Left/Right -- word navigation
    if (key == LogicalKeyboardKey.arrowLeft) {
      controller.selection.moveWordLeft(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      controller.selection.moveWordRight(extend: shift);
      controller.markNeedsNotify();
      return true;
    }

    // Ctrl+Home / Ctrl+End -- document navigation
    if (key == LogicalKeyboardKey.home) {
      controller.selection.moveToDocStart(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.end) {
      controller.selection.moveToDocEnd(extend: shift);
      controller.markNeedsNotify();
      return true;
    }

    // Ctrl+Backspace -- delete word left
    if (key == LogicalKeyboardKey.backspace) {
      _deleteWordLeft();
      return true;
    }
    // Ctrl+Delete -- delete word right
    if (key == LogicalKeyboardKey.delete) {
      _deleteWordRight();
      return true;
    }

    // Ctrl+B -- toggle bold
    if (key == LogicalKeyboardKey.keyB) {
      controller.toggleInlineFormat('**');
      return true;
    }
    // Ctrl+I -- toggle italic
    if (key == LogicalKeyboardKey.keyI) {
      controller.toggleInlineFormat('*');
      return true;
    }
    // Ctrl+Shift+K -- toggle strikethrough (check before Ctrl+K)
    if (key == LogicalKeyboardKey.keyK && shift) {
      controller.toggleInlineFormat('~~');
      return true;
    }
    // Ctrl+K -- insert link
    if (key == LogicalKeyboardKey.keyK) {
      controller.insertLink();
      return true;
    }

    // Ctrl+D -- select next occurrence of selection (or word at cursor)
    if (key == LogicalKeyboardKey.keyD) {
      controller.selectNextOccurrence();
      return true;
    }

    // Ctrl+L -- select current line
    if (key == LogicalKeyboardKey.keyL) {
      controller.selection.selectLine(controller.selection.cursor.line);
      controller.markNeedsNotify();
      return true;
    }

    // Ctrl+F -- find
    if (key == LogicalKeyboardKey.keyF) {
      onFind?.call();
      return true;
    }
    // Ctrl+H -- find and replace
    if (key == LogicalKeyboardKey.keyH) {
      onFindReplace?.call();
      return true;
    }

    return false;
  }

  // ---------------------------------------------------------------------------
  // Navigation keys
  // ---------------------------------------------------------------------------

  bool _handleNavigation(LogicalKeyboardKey key, bool shift) {
    if (key == LogicalKeyboardKey.arrowLeft) {
      controller.selection.moveLeft(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      controller.selection.moveRight(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      controller.selection.moveUp(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      controller.selection.moveDown(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.home) {
      controller.selection.moveToLineStart(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.end) {
      controller.selection.moveToLineEnd(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      controller.selection.pageUp(extend: shift);
      controller.markNeedsNotify();
      return true;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      controller.selection.pageDown(extend: shift);
      controller.markNeedsNotify();
      return true;
    }

    // Editing keys
    if (key == LogicalKeyboardKey.backspace) {
      controller.deleteBack();
      return true;
    }
    if (key == LogicalKeyboardKey.delete) {
      controller.deleteForward();
      return true;
    }
    if (key == LogicalKeyboardKey.enter) {
      _handleEnter();
      return true;
    }
    if (key == LogicalKeyboardKey.tab) {
      if (shift) {
        controller.dedentLines();
      } else if (controller.selection.hasSelection) {
        controller.indentLines();
      } else if (_isInCodeBlock()) {
        controller.insertText('    ');
      } else {
        controller.insertText('  ');
      }
      return true;
    }

    return false;
  }

  // ---------------------------------------------------------------------------
  // Alt shortcuts
  // ---------------------------------------------------------------------------

  bool _handleAltShortcut(LogicalKeyboardKey key, bool shift) {
    // Alt+Up -- move line up
    if (key == LogicalKeyboardKey.arrowUp) {
      final line = controller.selection.cursor.line;
      final col = controller.selection.cursor.column;
      controller.moveLineUp(line);
      if (line > 0) {
        controller.selection.moveTo(BufferPosition(line - 1, col));
        controller.markNeedsNotify();
      }
      return true;
    }
    // Alt+Down -- move line down
    if (key == LogicalKeyboardKey.arrowDown && !shift) {
      final line = controller.selection.cursor.line;
      final col = controller.selection.cursor.column;
      controller.moveLineDown(line);
      if (line < controller.lineCount - 1) {
        controller.selection.moveTo(BufferPosition(line + 1, col));
        controller.markNeedsNotify();
      }
      return true;
    }
    // Alt+Shift+Down -- duplicate line
    if (key == LogicalKeyboardKey.arrowDown && shift) {
      final line = controller.selection.cursor.line;
      final col = controller.selection.cursor.column;
      controller.duplicateLine(line);
      controller.selection.moveTo(BufferPosition(line + 1, col));
      controller.markNeedsNotify();
      return true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Enter handling (list auto-continue)
  // ---------------------------------------------------------------------------

  /// Regular expression matching a list prefix: `- `, `* `, `+ `,
  /// `1. `, `12. `, etc., with optional leading whitespace.
  static final _listPrefixRe = RegExp(r'^(\s*)([-*+]|\d+\.)\s');

  /// Regular expression for a checkbox prefix `- [ ] ` or `- [x] `.
  static final _checkboxPrefixRe = RegExp(r'^(\s*[-*+])\s\[[ xX]\]\s');

  void _handleEnter() {
    final pos = controller.selection.cursor;
    final line = controller.lineAt(pos.line);

    // Check for list prefix.
    final match = _listPrefixRe.firstMatch(line);
    if (match != null) {
      final fullPrefix = match.group(0)!;

      // If the line is *only* the prefix (empty item), remove it instead.
      if (line.trimRight() == fullPrefix.trimRight()) {
        // Delete the prefix, leaving an empty line, and insert newline.
        final range = BufferRange(
          BufferPosition(pos.line, 0),
          BufferPosition(pos.line, line.length),
        );
        controller.selection.setSelection(range.start, range.end);
        controller.insertText('');
        controller.insertNewline();
        return;
      }

      // Check for checkbox — strip the check state.
      final cbMatch = _checkboxPrefixRe.firstMatch(line);
      if (cbMatch != null) {
        final prefix = '${cbMatch.group(1)} [ ] ';
        controller.insertText('\n$prefix');
        return;
      }

      // For ordered lists, increment the number.
      final indent = match.group(1)!;
      final marker = match.group(2)!;
      final numMatch = RegExp(r'^\d+').firstMatch(marker);
      if (numMatch != null) {
        final num = int.parse(numMatch.group(0)!);
        controller.insertText('\n$indent${num + 1}. ');
      } else {
        controller.insertText('\n$fullPrefix');
      }
      return;
    }

    controller.insertNewline();
  }

  // ---------------------------------------------------------------------------
  // Code block detection
  // ---------------------------------------------------------------------------

  bool _isInCodeBlock() {
    final cursorLine = controller.selection.cursor.line;
    bool inFence = false;
    for (int i = 0; i < cursorLine; i++) {
      final line = controller.lineAt(i);
      if (RegExp(r'^```|^~~~').hasMatch(line.trimLeft())) {
        inFence = !inFence;
      }
    }
    return inFence;
  }

  // ---------------------------------------------------------------------------
  // Word deletion
  // ---------------------------------------------------------------------------

  void _deleteWordLeft() {
    if (controller.selection.hasSelection) {
      controller.deleteBack();
      return;
    }
    final start = controller.selection.cursor;
    controller.selection.moveWordLeft();
    final end = controller.selection.cursor;
    if (start != end) {
      final range = BufferRange(end, start);
      controller.selection.moveTo(start);
      controller.selection.setSelection(range.start, range.end);
      controller.deleteBack();
    }
  }

  void _deleteWordRight() {
    if (controller.selection.hasSelection) {
      controller.deleteForward();
      return;
    }
    final start = controller.selection.cursor;
    controller.selection.moveWordRight();
    final end = controller.selection.cursor;
    if (start != end) {
      controller.selection.setSelection(start, end);
      controller.deleteForward();
    }
  }

  // ---------------------------------------------------------------------------
  // Auto-pair helpers
  // ---------------------------------------------------------------------------

  bool _shouldPairQuote(String quote) {
    // Always pair if there is a selection.
    if (controller.selection.hasSelection) return true;
    final pos = controller.selection.cursor;
    final line = controller.lineAt(pos.line);
    // Pair if at line start or preceded by whitespace/opening bracket.
    if (pos.column == 0) return true;
    final prevChar = line[pos.column - 1];
    return prevChar == ' ' ||
        prevChar == '\t' ||
        prevChar == '(' ||
        prevChar == '[' ||
        prevChar == '{';
  }

  // ---------------------------------------------------------------------------
  // Clipboard operations
  // ---------------------------------------------------------------------------

  /// Copies the current selection to the system clipboard.
  void _copySelection() {
    if (!controller.selection.hasSelection) return;
    final range = controller.selection.selection;
    final text = controller.buffer.textInRange(range);
    Clipboard.setData(ClipboardData(text: text));
  }

  /// Cuts the current selection to the system clipboard.
  void _cutSelection() {
    if (!controller.selection.hasSelection) return;
    _copySelection();
    controller.deleteBack();
  }

  /// Pastes text from the system clipboard at the current cursor position.
  ///
  /// Smart paste: if text is selected and clipboard contains a URL,
  /// wraps the selection as a Markdown link `[selected](url)`.
  void _paste() {
    Clipboard.getData(Clipboard.kTextPlain).then((data) {
      if (data?.text == null || data!.text!.isEmpty) return;
      final clipText = data.text!;

      // Smart paste: URL + selection → Markdown link.
      if (controller.selection.hasSelection && _looksLikeUrl(clipText)) {
        final sel = controller.selection.selection;
        final selectedText = controller.buffer.textInRange(sel);
        controller.insertText('[$selectedText]($clipText)');
        return;
      }

      controller.insertText(clipText);
    });
  }

  /// Heuristic: does the string look like a URL?
  static bool _looksLikeUrl(String s) {
    final trimmed = s.trim();
    if (trimmed.contains('\n')) return false;
    return trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('ftp://');
  }
}
