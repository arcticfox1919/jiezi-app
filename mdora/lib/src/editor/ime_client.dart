/// IME (Input Method Editor) bridge using [DeltaTextInputClient].
///
/// Translates platform text-input deltas into [MdoraEditorController]
/// operations. This is critical for CJK composing, emoji input, and
/// any platform that communicates via incremental deltas rather than
/// committed characters.
library;

import 'dart:async';

import 'package:flutter/services.dart';

import '../core/models.dart';
import 'editor_controller.dart';
import 'input_handler.dart';

/// Bridges the platform text input system to the editor controller.
///
/// The owning widget should call [attach] when it receives focus and
/// [detach] when focus is lost.
class ImeClient implements DeltaTextInputClient {
  final MdoraEditorController controller;
  final InputHandler inputHandler;

  TextInputConnection? _connection;

  /// Whether the IME is currently composing (e.g. pinyin underline).
  bool get isComposing => _composingRange != null;

  TextRange? _composingRange;

  ImeClient({required this.controller, required this.inputHandler});

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Opens a connection to the platform text input system.
  void attach() {
    _connection = TextInput.attach(
      this,
      const TextInputConfiguration(
        inputType: TextInputType.multiline,
        inputAction: TextInputAction.newline,
        enableDeltaModel: true,
        autocorrect: false,
        enableSuggestions: false,
      ),
    );
    _connection!.show();
    _syncEditingState();
  }

  /// Closes the platform connection.
  void detach() {
    _connection?.close();
    _connection = null;
    _composingRange = null;
  }

  /// Whether a connection is currently open.
  bool get isAttached => _connection != null && _connection!.attached;

  /// Notifies the platform of the current editing state.
  ///
  /// Should be called after every controller mutation.
  void syncState() => _syncEditingState();

  // ---------------------------------------------------------------------------
  // DeltaTextInputClient
  // ---------------------------------------------------------------------------

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> deltas) {
    for (final delta in deltas) {
      if (delta is TextEditingDeltaInsertion) {
        _handleInsertion(delta);
      } else if (delta is TextEditingDeltaDeletion) {
        _handleDeletion(delta);
      } else if (delta is TextEditingDeltaReplacement) {
        _handleReplacement(delta);
      } else if (delta is TextEditingDeltaNonTextUpdate) {
        _handleNonTextUpdate(delta);
      }
    }
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    // Prefer delta model; this is a fallback — sync state back.
  }

  @override
  void performAction(TextInputAction action) {
    if (action == TextInputAction.newline) {
      controller.insertNewline();
      _syncEditingState();
    }
  }

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  @override
  void connectionClosed() {
    _connection = null;
    _composingRange = null;
  }

  @override
  AutofillScope? get currentAutofillScope => null;

  @override
  TextEditingValue? get currentTextEditingValue => _toTextEditingValue();

  @override
  void insertTextPlaceholder(Size size) {}

  @override
  void removeTextPlaceholder() {}

  @override
  void showToolbar() {}

  @override
  void performSelector(String selectorName) {}

  @override
  void didChangeInputControl(
    TextInputControl? oldControl,
    TextInputControl? newControl,
  ) {}

  @override
  void insertContent(KeyboardInsertedContent content) {
    // Handle rich content insertion (images, etc.) in the future.
  }

  // ---------------------------------------------------------------------------
  // Delta handlers
  // ---------------------------------------------------------------------------

  void _handleInsertion(TextEditingDeltaInsertion delta) {
    final char = delta.textInserted;
    _composingRange = delta.composing.isValid ? delta.composing : null;

    // If composing, just insert directly (no auto-pair).
    if (isComposing) {
      controller.insertText(char);
    } else {
      // Try auto-pairing first.
      if (!inputHandler.handleCharacterInput(char)) {
        controller.insertText(char);
      }
    }
    _syncEditingState();
  }

  void _handleDeletion(TextEditingDeltaDeletion delta) {
    _composingRange = delta.composing.isValid ? delta.composing : null;
    final range = delta.deletedRange;
    // Convert flat offsets to BufferPosition.
    final start = _offsetToPosition(range.start);
    final end = _offsetToPosition(range.end);
    controller.selection.setSelection(start, end);
    controller.deleteBack();
    _syncEditingState();
  }

  void _handleReplacement(TextEditingDeltaReplacement delta) {
    _composingRange = delta.composing.isValid ? delta.composing : null;
    final range = delta.replacedRange;
    final start = _offsetToPosition(range.start);
    final end = _offsetToPosition(range.end);
    controller.selection.setSelection(start, end);
    controller.insertText(delta.replacementText);
    _syncEditingState();
  }

  void _handleNonTextUpdate(TextEditingDeltaNonTextUpdate delta) {
    _composingRange = delta.composing.isValid ? delta.composing : null;
    // Update selection from the platform.
    final sel = delta.selection;
    final base = _offsetToPosition(sel.baseOffset);
    final extent = _offsetToPosition(sel.extentOffset);
    controller.selection.setSelection(base, extent);
    controller.markNeedsNotify();
  }

  // ---------------------------------------------------------------------------
  // Offset conversion
  // ---------------------------------------------------------------------------

  /// Converts a flat character offset (as the platform sees it) to a
  /// [BufferPosition].
  BufferPosition _offsetToPosition(int offset) {
    int remaining = offset;
    for (int line = 0; line < controller.lineCount; line++) {
      final len = controller.buffer.lineLength(line);
      if (remaining <= len) {
        return BufferPosition(line, remaining);
      }
      remaining -= len + 1; // +1 for the newline.
    }
    return controller.buffer.endPosition;
  }

  /// Converts a [BufferPosition] to a flat character offset.
  int _positionToOffset(BufferPosition pos) {
    int offset = 0;
    for (int line = 0; line < pos.line; line++) {
      offset += controller.buffer.lineLength(line) + 1;
    }
    return offset + pos.column;
  }

  // ---------------------------------------------------------------------------
  // State sync
  // ---------------------------------------------------------------------------

  TextEditingValue _toTextEditingValue() {
    final text = controller.text;
    final cursor = controller.selection.cursor;
    final anchor = controller.selection.anchor;
    final baseOffset = _positionToOffset(anchor);
    final extentOffset = _positionToOffset(cursor);

    return TextEditingValue(
      text: text,
      selection: TextSelection(
        baseOffset: baseOffset,
        extentOffset: extentOffset,
      ),
      composing: _composingRange ?? TextRange.empty,
    );
  }

  void _syncEditingState() {
    if (!isAttached) return;
    // setEditingState internally fires an unawaited Future via invokeMethod.
    // If the platform has already released the text input client, the Future
    // fails with a PlatformException that no synchronous try-catch can
    // intercept.  runZonedGuarded catches the async error instead.
    runZonedGuarded(() => _connection!.setEditingState(_toTextEditingValue()), (
      error,
      stack,
    ) {
      if (error is PlatformException) {
        // The platform released the text input client.  Clean up the stale
        // connection so the next attach() starts fresh.
        _connection?.close();
        _connection = null;
        _composingRange = null;
      }
    });
  }
}
