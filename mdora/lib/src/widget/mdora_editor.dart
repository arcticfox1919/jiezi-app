/// The main editor surface widget.
///
/// [MdoraEditor] combines a virtual-scrolling line display (each line
/// rendered by [LineEditorWidget]) with IME input, keyboard navigation,
/// mouse interaction, and cursor blinking. It owns the [FocusNode],
/// [ImeClient], and [InputHandler].
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/line_tokenizer.dart';
import '../core/models.dart';
import '../editor/editor_controller.dart';
import '../editor/ime_client.dart';
import '../editor/input_handler.dart';
import '../editor/line_editor_widget.dart';
import '../editor/render_line_editor.dart';
import '../editor/theme.dart';
import '../l10n/mdora_localizations.dart';
import 'find_replace_bar.dart';

/// A high-performance Markdown editor surface.
///
/// Renders lines via [SliverList] with [LineEditorWidget]s, handles
/// keyboard input through [InputHandler], and bridges to the platform
/// IME via [ImeClient].
class MdoraEditor extends StatefulWidget {
  /// The editor controller (must be created/disposed externally).
  final MdoraEditorController controller;

  /// Visual theme.
  final MdoraTheme theme;

  /// Whether the editor is read-only.
  final bool readOnly;

  /// Whether to auto-focus on mount.
  final bool autofocus;

  /// Localizable strings.
  final MdoraLocalizations localizations;

  /// Cursor blink interval.
  final Duration cursorBlinkInterval;

  /// External scroll controller.
  final ScrollController? scrollController;

  /// Called when a pinch-to-zoom gesture changes the scale factor.
  ///
  /// The callback receives the new cumulative scale factor (1.0 = original).
  /// Use this to adjust the editor theme's font size.
  final ValueChanged<double>? onScaleChanged;

  const MdoraEditor({
    super.key,
    required this.controller,
    required this.theme,
    this.readOnly = false,
    this.autofocus = false,
    this.localizations = const MdoraLocalizations(),
    this.cursorBlinkInterval = const Duration(milliseconds: 530),
    this.scrollController,
    this.onScaleChanged,
  });

  @override
  State<MdoraEditor> createState() => MdoraEditorState();
}

/// Editor state — public so callers can access `focusNode` if needed.
class MdoraEditorState extends State<MdoraEditor> {
  late final FocusNode focusNode;
  late InputHandler _inputHandler;
  late ImeClient _imeClient;
  late final ScrollController _scrollController;

  Timer? _cursorBlinkTimer;
  bool _cursorVisible = true;

  // Line state cache for tokenizer (cleared on content change).
  Map<int, LineState> _lineStates = {};

  /// Whether a scroll-into-view callback is already scheduled.
  bool _pendingCursorScroll = false;

  /// Timer for auto-scrolling during drag selection.
  Timer? _autoScrollTimer;

  /// Last known pointer position during drag (global coordinates).
  Offset? _autoScrollTarget;

  /// How far (in pixels) from the viewport edge auto-scroll activates.
  static const _autoScrollEdge = 40.0;

  /// Maximum pixels per auto-scroll tick (at 60 fps).
  static const _autoScrollMaxSpeed = 8.0;

  /// Cumulative scale factor from pinch-to-zoom gestures.
  double _cumulativeScale = 1.0;

  /// Scale at the start of the current pinch gesture.
  double _scaleStart = 1.0;

  /// Find/replace controller (lazy-created on first use).
  FindReplaceState? _findReplaceState;

  /// Whether the find/replace bar is visible.
  bool _showFindReplace = false;

  @override
  void initState() {
    super.initState();
    focusNode = FocusNode(debugLabel: 'MdoraEditor');
    _inputHandler = InputHandler(widget.controller);
    _imeClient = ImeClient(
      controller: widget.controller,
      inputHandler: _inputHandler,
    );
    _scrollController = widget.scrollController ?? ScrollController();

    _inputHandler.onFind = _openFind;
    _inputHandler.onFindReplace = _openFindReplace;

    widget.controller.addListener(_onControllerChanged);
    focusNode.addListener(_onFocusChanged);

    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        focusNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant MdoraEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _imeClient.detach();
      // Recreate handlers for the new controller.
      _inputHandler = InputHandler(widget.controller);
      _inputHandler.onFind = _openFind;
      _inputHandler.onFindReplace = _openFindReplace;
      _imeClient = ImeClient(
        controller: widget.controller,
        inputHandler: _inputHandler,
      );
      widget.controller.addListener(_onControllerChanged);
      _lineStates = {};
      if (focusNode.hasFocus && !widget.readOnly) {
        _imeClient.attach();
      }
    }
  }

  @override
  void dispose() {
    _stopBlinkTimer();
    _stopAutoScroll();
    _longPressTimer?.cancel();
    _findReplaceState?.removeListener(_onFindStateChanged);
    _findReplaceState?.dispose();
    widget.controller.removeListener(_onControllerChanged);
    focusNode.removeListener(_onFocusChanged);
    _imeClient.detach();
    focusNode.dispose();
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Callbacks
  // ---------------------------------------------------------------------------

  void _onControllerChanged() {
    // Clear line state cache when content changes to prevent unbounded growth.
    if (_lineStates.length > widget.controller.lineCount * 2) {
      _lineStates.clear();
    }
    setState(() {});
    if (_imeClient.isAttached) {
      _imeClient.syncState();
    }
    _restartBlinkTimer();
    _ensureCursorVisible();
  }

  void _onFocusChanged() {
    if (focusNode.hasFocus) {
      if (!widget.readOnly) {
        _imeClient.attach();
      }
      _startBlinkTimer();
    } else {
      _imeClient.detach();
      _stopBlinkTimer();
    }
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Find / Replace
  // ---------------------------------------------------------------------------

  void _openFind() {
    _findReplaceState ??= FindReplaceState(widget.controller)
      ..addListener(_onFindStateChanged);
    _findReplaceState!.showReplace = false;
    setState(() => _showFindReplace = true);
  }

  void _openFindReplace() {
    _findReplaceState ??= FindReplaceState(widget.controller)
      ..addListener(_onFindStateChanged);
    _findReplaceState!.showReplace = true;
    setState(() => _showFindReplace = true);
  }

  void _closeFindReplace() {
    setState(() => _showFindReplace = false);
    focusNode.requestFocus();
  }

  void _onFindStateChanged() {
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Cursor blink
  // ---------------------------------------------------------------------------

  void _startBlinkTimer() {
    _cursorVisible = true;
    _cursorBlinkTimer?.cancel();
    _cursorBlinkTimer = Timer.periodic(widget.cursorBlinkInterval, (_) {
      setState(() {
        _cursorVisible = !_cursorVisible;
      });
    });
  }

  void _stopBlinkTimer() {
    _cursorBlinkTimer?.cancel();
    _cursorBlinkTimer = null;
    _cursorVisible = true;
  }

  void _restartBlinkTimer() {
    if (focusNode.hasFocus) _startBlinkTimer();
  }

  // ---------------------------------------------------------------------------
  // Cursor scroll-into-view
  // ---------------------------------------------------------------------------

  void _ensureCursorVisible() {
    if (_pendingCursorScroll) return;
    _pendingCursorScroll = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingCursorScroll = false;
      if (!mounted) return;
      _scrollCursorIntoView();
    });
  }

  void _scrollCursorIntoView() {
    final cursorLine = widget.controller.selection.cursor.line;
    final cursorColumn = widget.controller.selection.cursor.column;

    RenderLineEditor? target;
    void visit(RenderObject child) {
      if (target != null) return;
      if (child is RenderLineEditor &&
          child.attached &&
          child.lineIndex == cursorLine) {
        target = child;
        return;
      }
      child.visitChildren(visit);
    }

    final root = context.findRenderObject();
    if (root != null) visit(root);

    if (target != null) {
      target!.showOnScreen(
        rect: target!.cursorRect(cursorColumn),
        duration: Duration.zero,
      );
    } else if (_scrollController.hasClients) {
      // Target line not yet built — estimate position and retry.
      final lineHeight = widget.theme.baseStyle.fontSize != null
          ? widget.theme.baseStyle.fontSize! * 1.5
          : 24.0;
      final pos = _scrollController.position;
      final estimated = (cursorLine * lineHeight).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      _scrollController.jumpTo(estimated);
      _ensureCursorVisible();
    }
  }

  // ---------------------------------------------------------------------------
  // Key handling
  // ---------------------------------------------------------------------------

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (widget.readOnly) return KeyEventResult.ignored;

    // Escape closes find/replace bar.
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _showFindReplace) {
      _closeFindReplace();
      return KeyEventResult.handled;
    }

    if (_inputHandler.handleKeyEvent(event)) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ---------------------------------------------------------------------------
  // Mouse / tap handling
  // ---------------------------------------------------------------------------

  /// Whether a drag-selection is in progress.
  bool _isDragging = false;

  /// Timestamp of the last pointer-down for double-click detection.
  DateTime? _lastPointerDownTime;

  /// Position of the last pointer-down for double-click detection.
  Offset? _lastPointerDownPos;

  /// Click counter for multi-click detection (2 = double, 3 = triple).
  int _clickCount = 0;

  /// Whether the current pointer sequence started with a secondary button.
  bool _isSecondaryDown = false;

  /// Timer for long-press detection on touch devices.
  Timer? _longPressTimer;

  /// Position stored for long-press word selection.
  Offset? _longPressPosition;

  /// Whether the current touch started a long-press word selection.
  bool _longPressTriggered = false;

  /// Whether the current pointer is from a touch device.
  bool _isTouchPointer = false;

  void _onPointerDown(PointerDownEvent event) {
    _isTouchPointer = event.kind == PointerDeviceKind.touch;
    _longPressTriggered = false;

    if (event.buttons == kSecondaryMouseButton) {
      _isSecondaryDown = true;
      focusNode.requestFocus();
      // Place cursor at click position if there is no active selection.
      if (!widget.controller.selection.hasSelection) {
        final position = _findLineEditorAt(event.position);
        if (position != null) {
          widget.controller.moveCursorTo(position);
        }
      }
      return;
    }
    _isSecondaryDown = false;
    focusNode.requestFocus();

    // Gutter click — select entire line.
    final gutterWidth = widget.theme.gutterWidth + widget.theme.gutterPadding;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox != null) {
      final localPos = renderBox.globalToLocal(event.position);
      if (localPos.dx < gutterWidth) {
        final position = _findLineEditorAt(event.position);
        if (position != null) {
          widget.controller.selection.selectLine(position.line);
          widget.controller.markNeedsNotify();
          _isDragging = false;
          return;
        }
      }
    }

    // Long-press detection for touch devices.
    if (_isTouchPointer) {
      _longPressPosition = event.position;
      _longPressTimer?.cancel();
      _longPressTimer = Timer(const Duration(milliseconds: 500), () {
        _longPressTriggered = true;
        final pos = _findLineEditorAt(_longPressPosition!);
        if (pos != null) {
          widget.controller.selection.selectWordAt(pos);
          widget.controller.markNeedsNotify();
        }
      });
    }

    // Multi-click detection (double-click = select word, triple = select line).
    final now = DateTime.now();
    final globalPos = event.position;
    final isContinuedClick =
        _lastPointerDownTime != null &&
        _lastPointerDownPos != null &&
        now.difference(_lastPointerDownTime!) <
            const Duration(milliseconds: 400) &&
        (globalPos - _lastPointerDownPos!).distance < 10;

    _lastPointerDownTime = now;
    _lastPointerDownPos = globalPos;

    if (isContinuedClick) {
      _clickCount++;
    } else {
      _clickCount = 1;
    }

    final position = _findLineEditorAt(globalPos);
    if (position == null) return;

    if (_clickCount >= 3) {
      // Triple-click: select entire line.
      widget.controller.selection.selectLine(position.line);
      widget.controller.markNeedsNotify();
      _isDragging = false;
      _clickCount = 0; // Reset to prevent quad-click issues.
    } else if (_clickCount == 2) {
      // Double-click: select word.
      widget.controller.selection.selectWordAt(position);
      widget.controller.markNeedsNotify();
      _isDragging = false;
    } else {
      widget.controller.moveCursorTo(position);
      _isDragging = true;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    // Cancel long-press if finger moved too far.
    if (_longPressTimer != null && _longPressPosition != null) {
      if ((event.position - _longPressPosition!).distance > 10) {
        _longPressTimer?.cancel();
        _longPressTimer = null;
      }
    }
    if (!_isDragging) return;
    _autoScrollTarget = event.position;
    final position = _findLineEditorAt(event.position);
    if (position != null) {
      widget.controller.selection.selectTo(position);
      widget.controller.markNeedsNotify();
    }
    _maybeStartAutoScroll();
  }

  void _onPointerUp(PointerUpEvent event) {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _stopAutoScroll();
    if (_isSecondaryDown) {
      _isSecondaryDown = false;
      _showContextMenu(event.position);
      return;
    }
    // If long-press already selected a word, don't change selection.
    if (_longPressTriggered) {
      _longPressTriggered = false;
      _isDragging = false;
      return;
    }
    _isDragging = false;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _scrollController.hasClients) {
      final pos = _scrollController.position;
      final target = (pos.pixels + event.scrollDelta.dy).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      _scrollController.jumpTo(target);
    }
  }

  // ---------------------------------------------------------------------------
  // Auto-scroll during drag selection
  // ---------------------------------------------------------------------------

  void _maybeStartAutoScroll() {
    _autoScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      _autoScrollTick,
    );
  }

  void _autoScrollTick(Timer timer) {
    if (!_isDragging || _autoScrollTarget == null) {
      _stopAutoScroll();
      return;
    }

    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !_scrollController.hasClients) return;

    final local = box.globalToLocal(_autoScrollTarget!);
    final viewportHeight = box.size.height;

    double scrollDelta = 0;
    if (local.dy < _autoScrollEdge) {
      // Pointer near top edge — scroll up.
      scrollDelta =
          -((_autoScrollEdge - local.dy) / _autoScrollEdge) *
          _autoScrollMaxSpeed;
    } else if (local.dy > viewportHeight - _autoScrollEdge) {
      // Pointer near bottom edge — scroll down.
      scrollDelta =
          ((local.dy - (viewportHeight - _autoScrollEdge)) / _autoScrollEdge) *
          _autoScrollMaxSpeed;
    }

    if (scrollDelta == 0) return;

    final pos = _scrollController.position;
    final target = (pos.pixels + scrollDelta).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    _scrollController.jumpTo(target);

    // Extend selection to match new scroll position.
    final position = _findLineEditorAt(_autoScrollTarget!);
    if (position != null) {
      widget.controller.selection.selectTo(position);
      widget.controller.markNeedsNotify();
    }
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    _autoScrollTarget = null;
  }

  void _showContextMenu(Offset globalPosition) {
    final overlay = Overlay.of(context);
    final l10n = widget.localizations;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _EditorContextMenu(
        position: globalPosition,
        hasSelection: widget.controller.selection.hasSelection,
        canUndo: widget.controller.undoRedo.canUndo,
        canRedo: widget.controller.undoRedo.canRedo,
        undoLabel: l10n.undo,
        redoLabel: l10n.redo,
        cutLabel: l10n.cut,
        copyLabel: l10n.copy,
        pasteLabel: l10n.paste,
        selectAllLabel: l10n.selectAll,
        onUndo: () {
          entry.remove();
          widget.controller.undo();
        },
        onRedo: () {
          entry.remove();
          widget.controller.redo();
        },
        onCut: () {
          entry.remove();
          _cutSelection();
        },
        onCopy: () {
          entry.remove();
          _copySelection();
        },
        onPaste: () {
          entry.remove();
          _pasteClipboard();
        },
        onSelectAll: () {
          entry.remove();
          widget.controller.selectAll();
        },
        onDismiss: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  void _copySelection() {
    if (!widget.controller.selection.hasSelection) return;
    final range = widget.controller.selection.selection;
    final text = widget.controller.buffer.textInRange(range);
    Clipboard.setData(ClipboardData(text: text));
  }

  void _cutSelection() {
    if (!widget.controller.selection.hasSelection) return;
    _copySelection();
    widget.controller.deleteBack();
  }

  void _pasteClipboard() {
    Clipboard.getData(Clipboard.kTextPlain).then((data) {
      if (data?.text != null && data!.text!.isNotEmpty) {
        widget.controller.insertText(data.text!);
      }
    });
  }

  /// Finds the [RenderLineEditor] at [globalPos] by traversing the render
  /// tree without triggering a hit-test cascade, avoiding re-entrancy
  /// issues during pointer-event callbacks.
  BufferPosition? _findLineEditorAt(Offset globalPos) {
    final renderObject = context.findRenderObject();
    if (renderObject == null) return null;

    BufferPosition? result;

    void visit(RenderObject child) {
      if (result != null) return;
      if (child is RenderLineEditor && child.attached && child.hasSize) {
        final local = child.globalToLocal(globalPos);
        if (local.dy >= 0 && local.dy < child.size.height) {
          result = child.getBufferPosition(local);
          return;
        }
      }
      child.visitChildren(visit);
    }

    visit(renderObject);
    return result;
  }

  // ---------------------------------------------------------------------------
  // Line tokenization
  // ---------------------------------------------------------------------------

  List<LineToken> _tokensForLine(int lineIndex) {
    final lineText = widget.controller.lineAt(lineIndex);
    final prevState = lineIndex > 0
        ? (_lineStates[lineIndex - 1] ?? LineState.normal)
        : LineState.normal;
    final result = widget.controller.tokenizer.tokenize(lineText, prevState);
    _lineStates[lineIndex] = result.nextState;
    return result.tokens;
  }

  // ---------------------------------------------------------------------------
  // Selection helpers
  // ---------------------------------------------------------------------------

  ({int start, int end})? _selectionRangeForLine(int lineIndex) {
    final sel = widget.controller.selection.selection;
    if (sel.isCollapsed) return null;
    if (lineIndex < sel.start.line || lineIndex > sel.end.line) return null;

    final lineLen = widget.controller.buffer.lineLength(lineIndex);
    final start = lineIndex == sel.start.line ? sel.start.column : 0;
    final end = lineIndex == sel.end.line ? sel.end.column : lineLen;
    return (start: start, end: end);
  }

  int? _cursorColumnForLine(int lineIndex) {
    if (!focusNode.hasFocus || !_cursorVisible) return null;
    if (widget.controller.selection.cursor.line != lineIndex) return null;
    return widget.controller.selection.cursor.column;
  }

  List<({int start, int end})>? _matchRangesForLine(int lineIndex) {
    if (_findReplaceState == null || _findReplaceState!.matches.isEmpty) {
      return null;
    }
    final result = <({int start, int end})>[];
    for (final match in _findReplaceState!.matches) {
      if (match.start.line > lineIndex || match.end.line < lineIndex) continue;
      final start = match.start.line == lineIndex ? match.start.column : 0;
      final end = match.end.line == lineIndex
          ? match.end.column
          : widget.controller.buffer.lineLength(lineIndex);
      result.add((start: start, end: end));
    }
    return result.isEmpty ? null : result;
  }

  // ---------------------------------------------------------------------------
  // Bracket matching
  // ---------------------------------------------------------------------------

  static const _openBrackets = '([{';
  static const _closeBrackets = ')]}';

  /// Returns (line, column) of the matching bracket for the cursor line,
  /// and the column of the bracket under/before the cursor on
  /// [bracketLine] (should == cursor line).
  ({int line, int col})? _matchingBracketAt(int cursorLine, int cursorCol) {
    final lineText = widget.controller.lineAt(cursorLine);

    // Check char at cursor or before cursor for a bracket.
    int? bracketCol;
    if (cursorCol < lineText.length && _isBracketChar(lineText[cursorCol])) {
      bracketCol = cursorCol;
    } else if (cursorCol > 0 && _isBracketChar(lineText[cursorCol - 1])) {
      bracketCol = cursorCol - 1;
    }
    if (bracketCol == null) return null;

    final ch = lineText[bracketCol];
    final openIdx = _openBrackets.indexOf(ch);
    if (openIdx >= 0) {
      return _findMatchForward(
        cursorLine,
        bracketCol,
        ch,
        _closeBrackets[openIdx],
      );
    }
    final closeIdx = _closeBrackets.indexOf(ch);
    if (closeIdx >= 0) {
      return _findMatchBackward(
        cursorLine,
        bracketCol,
        ch,
        _openBrackets[closeIdx],
      );
    }
    return null;
  }

  bool _isBracketChar(String ch) =>
      _openBrackets.contains(ch) || _closeBrackets.contains(ch);

  ({int line, int col})? _findMatchForward(
    int startLine,
    int startCol,
    String open,
    String close,
  ) {
    int depth = 0;
    final lineCount = widget.controller.lineCount;
    for (int line = startLine; line < lineCount; line++) {
      final text = widget.controller.lineAt(line);
      final startC = line == startLine ? startCol : 0;
      for (int c = startC; c < text.length; c++) {
        if (text[c] == open) {
          depth++;
        } else if (text[c] == close) {
          depth--;
          if (depth == 0) return (line: line, col: c);
        }
      }
    }
    return null;
  }

  ({int line, int col})? _findMatchBackward(
    int startLine,
    int startCol,
    String close,
    String open,
  ) {
    int depth = 0;
    for (int line = startLine; line >= 0; line--) {
      final text = widget.controller.lineAt(line);
      final startC = line == startLine ? startCol : text.length - 1;
      for (int c = startC; c >= 0; c--) {
        if (text[c] == close) {
          depth++;
        } else if (text[c] == open) {
          depth--;
          if (depth == 0) return (line: line, col: c);
        }
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final lineCount = widget.controller.lineCount;
    final cursorLine = widget.controller.selection.cursor.line;
    final cursorCol = widget.controller.selection.cursor.column;

    // Compute bracket matching.
    final matchResult = _matchingBracketAt(cursorLine, cursorCol);
    // bracketCol on cursorLine and matchResult give us two locations.
    int? cursorBracketCol;
    if (matchResult != null) {
      final lineText = widget.controller.lineAt(cursorLine);
      if (cursorCol < lineText.length && _isBracketChar(lineText[cursorCol])) {
        cursorBracketCol = cursorCol;
      } else if (cursorCol > 0 && _isBracketChar(lineText[cursorCol - 1])) {
        cursorBracketCol = cursorCol - 1;
      }
    }

    Widget editorSurface = Semantics(
      label: 'Markdown editor',
      textField: true,
      multiline: true,
      focused: focusNode.hasFocus,
      child: Focus(
        focusNode: focusNode,
        onKeyEvent: _onKeyEvent,
        child: Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerSignal: _onPointerSignal,
          behavior: HitTestBehavior.opaque,
          child: CustomScrollView(
            // Allow touch-based scrolling for touch devices.
            // Mouse scroll is handled via onPointerSignal.
            physics: const ClampingScrollPhysics(),
            controller: _scrollController,
            slivers: [
              SliverList.builder(
                itemCount: lineCount,
                itemBuilder: (context, index) {
                  // Bracket highlight for this line.
                  int? bracket;
                  if (matchResult != null) {
                    if (index == cursorLine) {
                      bracket = cursorBracketCol;
                    }
                    if (index == matchResult.line) {
                      bracket = matchResult.col;
                    }
                  }

                  return LineEditorWidget(
                    text: widget.controller.lineAt(index),
                    lineIndex: index,
                    tokens: _tokensForLine(index),
                    theme: widget.theme,
                    selectionRange: _selectionRangeForLine(index),
                    cursorColumn: _cursorColumnForLine(index),
                    isActiveLine: index == cursorLine && focusNode.hasFocus,
                    matchRanges: _matchRangesForLine(index),
                    bracketHighlight: bracket,
                  );
                },
              ),
              // Bottom padding so the last line is not flush with the edge.
              const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
            ],
          ),
        ),
      ),
    );

    // Wrap with pinch-to-zoom support when callback is provided.
    if (widget.onScaleChanged != null) {
      editorSurface = GestureDetector(
        onScaleStart: (_) => _scaleStart = _cumulativeScale,
        onScaleUpdate: (details) {
          if (details.pointerCount < 2) return;
          _cumulativeScale = (_scaleStart * details.scale).clamp(0.5, 3.0);
          widget.onScaleChanged!(_cumulativeScale);
        },
        child: editorSurface,
      );
    }

    if (!_showFindReplace) return editorSurface;

    return Column(
      children: [
        FindReplaceBar(
          state: _findReplaceState!,
          onClose: _closeFindReplace,
          localizations: widget.localizations,
        ),
        Expanded(child: editorSurface),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Context menu overlay
// ---------------------------------------------------------------------------

/// A simple right-click context menu displayed as an overlay.
class _EditorContextMenu extends StatelessWidget {
  final Offset position;
  final bool hasSelection;
  final bool canUndo;
  final bool canRedo;
  final String undoLabel;
  final String redoLabel;
  final String cutLabel;
  final String copyLabel;
  final String pasteLabel;
  final String selectAllLabel;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onCut;
  final VoidCallback onCopy;
  final VoidCallback onPaste;
  final VoidCallback onSelectAll;
  final VoidCallback onDismiss;

  const _EditorContextMenu({
    required this.position,
    required this.hasSelection,
    required this.canUndo,
    required this.canRedo,
    required this.undoLabel,
    required this.redoLabel,
    required this.cutLabel,
    required this.copyLabel,
    required this.pasteLabel,
    required this.selectAllLabel,
    required this.onUndo,
    required this.onRedo,
    required this.onCut,
    required this.onCopy,
    required this.onPaste,
    required this.onSelectAll,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Full-screen barrier: any click (left or right) outside the menu
        // dismisses it immediately.
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => onDismiss(),
            child: const SizedBox.expand(),
          ),
        ),
        // Position the menu, clamping to screen edges.
        LayoutBuilder(
          builder: (context, constraints) {
            const menuWidth = 220.0;
            const itemHeight = 32.0;
            final itemCount = _countItems();
            final menuHeight = itemCount * itemHeight;

            final screenW = constraints.maxWidth;
            final screenH = constraints.maxHeight;

            final dx = (position.dx + menuWidth > screenW)
                ? (position.dx - menuWidth).clamp(0.0, screenW - menuWidth)
                : position.dx;
            final dy = (position.dy + menuHeight > screenH)
                ? (position.dy - menuHeight).clamp(0.0, screenH - menuHeight)
                : position.dy;

            return Positioned(left: dx, top: dy, child: _buildMenu());
          },
        ),
      ],
    );
  }

  int _countItems() {
    int count = 0;
    if (canUndo) count++;
    if (canRedo) count++;
    if (canUndo || canRedo) count++; // divider
    if (hasSelection) count += 2; // cut + copy
    count++; // paste
    count++; // divider
    count++; // select all
    return count;
  }

  Widget _buildMenu() {
    final items = <Widget>[];

    if (canUndo) {
      items.add(
        _ContextMenuItemWidget(
          label: undoLabel,
          shortcut: 'Ctrl+Z',
          onTap: onUndo,
        ),
      );
    }
    if (canRedo) {
      items.add(
        _ContextMenuItemWidget(
          label: redoLabel,
          shortcut: 'Ctrl+Y',
          onTap: onRedo,
        ),
      );
    }
    if (canUndo || canRedo) {
      items.add(const _ContextMenuDivider());
    }

    if (hasSelection) {
      items.add(
        _ContextMenuItemWidget(
          label: cutLabel,
          shortcut: 'Ctrl+X',
          onTap: onCut,
        ),
      );
      items.add(
        _ContextMenuItemWidget(
          label: copyLabel,
          shortcut: 'Ctrl+C',
          onTap: onCopy,
        ),
      );
    }
    items.add(
      _ContextMenuItemWidget(
        label: pasteLabel,
        shortcut: 'Ctrl+V',
        onTap: onPaste,
      ),
    );
    items.add(const _ContextMenuDivider());
    items.add(
      _ContextMenuItemWidget(
        label: selectAllLabel,
        shortcut: 'Ctrl+A',
        onTap: onSelectAll,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 220,
        decoration: BoxDecoration(
          color: const Color(0xFF2D2D2D),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x80000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      ),
    );
  }
}

/// A thin horizontal divider inside the context menu.
class _ContextMenuDivider extends StatelessWidget {
  const _ContextMenuDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: const Color(0xFF505050),
    );
  }
}

/// A single context menu item with hover highlight and shortcut hint.
class _ContextMenuItemWidget extends StatefulWidget {
  final String label;
  final String? shortcut;
  final VoidCallback onTap;

  const _ContextMenuItemWidget({
    required this.label,
    this.shortcut,
    required this.onTap,
  });

  @override
  State<_ContextMenuItemWidget> createState() => _ContextMenuItemWidgetState();
}

class _ContextMenuItemWidgetState extends State<_ContextMenuItemWidget> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Container(
            color: _hovered ? const Color(0xFF094771) : null,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.label,
                  style: const TextStyle(
                    color: Color(0xFFD4D4D4),
                    fontSize: 13,
                    decoration: TextDecoration.none,
                  ),
                ),
                if (widget.shortcut != null)
                  Text(
                    widget.shortcut!,
                    style: const TextStyle(
                      color: Color(0xFF858585),
                      fontSize: 12,
                      decoration: TextDecoration.none,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
