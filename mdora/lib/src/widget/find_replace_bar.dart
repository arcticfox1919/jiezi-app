/// A find-and-replace overlay bar for the mdora editor.
///
/// Appears at the top of the editor with an animated slide-down.
/// Supports case-sensitive toggle, regex mode, and match navigation.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/models.dart';
import '../editor/editor_controller.dart';
import '../l10n/mdora_localizations.dart';

/// Tracks find/replace state and computes match positions.
class FindReplaceState extends ChangeNotifier {
  final MdoraEditorController editor;

  String _query = '';
  String _replacement = '';
  bool _caseSensitive = false;
  bool _useRegex = false;
  bool _showReplace = false;

  List<BufferRange> _matches = [];
  int _currentIndex = -1;

  FindReplaceState(this.editor);

  // -- Read API --

  String get query => _query;
  String get replacement => _replacement;
  bool get caseSensitive => _caseSensitive;
  bool get useRegex => _useRegex;
  bool get showReplace => _showReplace;
  List<BufferRange> get matches => _matches;
  int get currentIndex => _currentIndex;
  int get matchCount => _matches.length;

  // -- Write API --

  set query(String value) {
    if (_query == value) return;
    _query = value;
    _search();
    notifyListeners();
  }

  set caseSensitive(bool value) {
    if (_caseSensitive == value) return;
    _caseSensitive = value;
    _search();
    notifyListeners();
  }

  set useRegex(bool value) {
    if (_useRegex == value) return;
    _useRegex = value;
    _search();
    notifyListeners();
  }

  set showReplace(bool value) {
    if (_showReplace == value) return;
    _showReplace = value;
    notifyListeners();
  }

  set replacement(String value) {
    _replacement = value;
  }

  /// Moves to the next match and selects it.
  void nextMatch() {
    if (_matches.isEmpty) return;
    _currentIndex = (_currentIndex + 1) % _matches.length;
    _selectCurrent();
    notifyListeners();
  }

  /// Moves to the previous match and selects it.
  void prevMatch() {
    if (_matches.isEmpty) return;
    _currentIndex = (_currentIndex - 1 + _matches.length) % _matches.length;
    _selectCurrent();
    notifyListeners();
  }

  /// Replaces the current match and advances to the next.
  void replaceCurrent() {
    if (_matches.isEmpty || _currentIndex < 0) return;
    final match = _matches[_currentIndex];
    editor.selection.setSelection(match.start, match.end);
    editor.insertText(_replacement);
    _search();
    // Keep index in bounds.
    if (_matches.isNotEmpty) {
      _currentIndex = _currentIndex.clamp(0, _matches.length - 1);
      _selectCurrent();
    } else {
      _currentIndex = -1;
    }
    notifyListeners();
  }

  /// Replaces all matches.
  void replaceAll() {
    if (_matches.isEmpty) return;
    // Replace from end to start to preserve earlier offsets.
    for (int i = _matches.length - 1; i >= 0; i--) {
      final match = _matches[i];
      editor.selection.setSelection(match.start, match.end);
      editor.insertText(_replacement);
    }
    _search();
    _currentIndex = -1;
    notifyListeners();
  }

  void _search() {
    _matches = [];
    _currentIndex = -1;
    if (_query.isEmpty) return;

    final fullText = editor.buffer.text;
    try {
      final Pattern pattern;
      if (_useRegex) {
        pattern = RegExp(
          _query,
          caseSensitive: _caseSensitive,
          multiLine: true,
        );
      } else {
        pattern = RegExp(RegExp.escape(_query), caseSensitive: _caseSensitive);
      }

      for (final m in pattern.allMatches(fullText)) {
        if (m.start == m.end) continue; // Skip zero-length matches.
        final start = _positionOf(m.start);
        final end = _positionOf(m.end);
        _matches.add(BufferRange(start, end));
      }
    } on FormatException {
      // Invalid regex — ignore.
    }

    if (_matches.isNotEmpty) {
      // Find the match closest to (at or after) the current cursor.
      final cursorOffset = _offsetOf(editor.selection.cursor);
      _currentIndex = 0;
      for (int i = 0; i < _matches.length; i++) {
        if (_offsetOf(_matches[i].start) >= cursorOffset) {
          _currentIndex = i;
          break;
        }
      }
      _selectCurrent();
    }
  }

  void _selectCurrent() {
    if (_currentIndex < 0 || _currentIndex >= _matches.length) return;
    final match = _matches[_currentIndex];
    editor.selection.setSelection(match.start, match.end);
    editor.markNeedsNotify();
  }

  int _offsetOf(BufferPosition pos) {
    int offset = 0;
    for (int i = 0; i < pos.line; i++) {
      offset += editor.buffer.lineLength(i) + 1;
    }
    return offset + pos.column;
  }

  BufferPosition _positionOf(int offset) {
    int remaining = offset;
    for (int i = 0; i < editor.buffer.lineCount; i++) {
      final lineLen = editor.buffer.lineLength(i);
      if (remaining <= lineLen) {
        return BufferPosition(i, remaining);
      }
      remaining -= lineLen + 1;
    }
    return editor.buffer.endPosition;
  }
}

/// A compact find-and-replace bar for the editor.
class FindReplaceBar extends StatefulWidget {
  /// The find/replace state controller.
  final FindReplaceState state;

  /// Called when the user closes the bar.
  final VoidCallback onClose;

  /// Localizations.
  final MdoraLocalizations localizations;

  const FindReplaceBar({
    super.key,
    required this.state,
    required this.onClose,
    this.localizations = const MdoraLocalizations(),
  });

  @override
  State<FindReplaceBar> createState() => _FindReplaceBarState();
}

class _FindReplaceBarState extends State<FindReplaceBar> {
  late final TextEditingController _findCtrl;
  late final TextEditingController _replaceCtrl;
  late final FocusNode _findFocus;

  @override
  void initState() {
    super.initState();
    _findCtrl = TextEditingController(text: widget.state.query);
    _replaceCtrl = TextEditingController(text: widget.state.replacement);
    _findFocus = FocusNode();
    widget.state.addListener(_onStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _findFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _findCtrl.dispose();
    _replaceCtrl.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.localizations;
    final s = widget.state;
    final matchInfo = s.matchCount == 0
        ? (s.query.isEmpty ? '' : l10n.noMatches)
        : l10n.formatMatchCount(s.currentIndex + 1, s.matchCount);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const BoxDecoration(
        color: Color(0xFF252526),
        border: Border(bottom: BorderSide(color: Color(0xFF3C3C3C))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Find row
          Row(
            children: [
              // Expand/collapse replace
              _iconButton(
                icon: s.showReplace ? '▾' : '▸',
                onTap: () => s.showReplace = !s.showReplace,
                tooltip: l10n.replacePlaceholder,
              ),
              const SizedBox(width: 4),
              // Find input
              Expanded(
                child: _buildInput(
                  controller: _findCtrl,
                  focusNode: _findFocus,
                  placeholder: l10n.findPlaceholder,
                  onChanged: (v) => s.query = v,
                  onSubmitted: (_) => s.nextMatch(),
                ),
              ),
              const SizedBox(width: 4),
              // Match count
              SizedBox(
                width: 80,
                child: Text(
                  matchInfo,
                  style: const TextStyle(
                    color: Color(0xFF858585),
                    fontSize: 12,
                    decoration: TextDecoration.none,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              // Aa (case sensitive)
              _toggleButton(
                label: 'Aa',
                active: s.caseSensitive,
                onTap: () => s.caseSensitive = !s.caseSensitive,
              ),
              // .* (regex)
              _toggleButton(
                label: '.*',
                active: s.useRegex,
                onTap: () => s.useRegex = !s.useRegex,
              ),
              const SizedBox(width: 4),
              // Previous / Next
              _iconButton(icon: '↑', onTap: s.prevMatch, tooltip: 'Previous'),
              _iconButton(icon: '↓', onTap: s.nextMatch, tooltip: 'Next'),
              const SizedBox(width: 4),
              // Close
              _iconButton(icon: '✕', onTap: widget.onClose, tooltip: 'Close'),
            ],
          ),
          // Replace row
          if (s.showReplace) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const SizedBox(width: 28), // align with find input
                Expanded(
                  child: _buildInput(
                    controller: _replaceCtrl,
                    placeholder: l10n.replacePlaceholder,
                    onChanged: (v) => s.replacement = v,
                    onSubmitted: (_) => s.replaceCurrent(),
                  ),
                ),
                const SizedBox(width: 88), // align with match count
                _iconButton(
                  icon: '⇄',
                  onTap: s.replaceCurrent,
                  tooltip: l10n.replaceAction,
                ),
                _iconButton(
                  icon: '⇉',
                  onTap: s.replaceAll,
                  tooltip: l10n.replaceAllAction,
                ),
                const SizedBox(width: 52), // align with prev/next/close
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    FocusNode? focusNode,
    required String placeholder,
    required ValueChanged<String> onChanged,
    ValueChanged<String>? onSubmitted,
  }) {
    return SizedBox(
      height: 26,
      child: EditableText(
        controller: controller,
        focusNode: focusNode ?? FocusNode(),
        style: const TextStyle(
          color: Color(0xFFD4D4D4),
          fontSize: 13,
          decoration: TextDecoration.none,
        ),
        cursorColor: const Color(0xFFAEAFAD),
        backgroundCursorColor: const Color(0xFF3C3C3C),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        inputFormatters: const [],
      ),
    );
  }

  Widget _iconButton({
    required String icon,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(
              icon,
              style: const TextStyle(
                color: Color(0xFFD4D4D4),
                fontSize: 14,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      toggled: active,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: active ? const Color(0xFF094771) : null,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(
                color: active
                    ? const Color(0xFF094771)
                    : const Color(0xFF505050),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: active
                    ? const Color(0xFFFFFFFF)
                    : const Color(0xFF858585),
                fontSize: 12,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
