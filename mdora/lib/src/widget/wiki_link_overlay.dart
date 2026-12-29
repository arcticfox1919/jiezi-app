/// WikiLink autocomplete overlay.
///
/// Watches the editor controller for `[[` input and shows a
/// suggestion list via a callback-based provider interface.
/// The overlay is positioned near the cursor.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/models.dart';
import '../editor/editor_controller.dart';

/// Provides WikiLink search results asynchronously.
typedef WikiLinkSearchProvider = Future<List<String>> Function(String query);

/// Callback when a wiki link suggestion is selected.
typedef WikiLinkSelected = void Function(String target);

/// Overlay that shows WikiLink suggestions when `[[` is typed.
class WikiLinkOverlay extends StatefulWidget {
  /// The editor controller to monitor.
  final MdoraEditorController controller;

  /// Async search provider.
  final WikiLinkSearchProvider searchProvider;

  /// Called when a suggestion is selected.
  final WikiLinkSelected? onSelected;

  /// Maximum number of suggestions to display.
  final int maxSuggestions;

  /// Background colour of the overlay.
  final Color backgroundColor;

  /// Text style for suggestions.
  final TextStyle textStyle;

  /// Text style for the highlighted suggestion.
  final TextStyle selectedTextStyle;

  /// Approximate line height for positioning the overlay.
  final double lineHeight;

  /// Horizontal offset for the gutter (gutter width + padding).
  final double gutterOffset;

  /// The child widget (typically the editor).
  final Widget child;

  const WikiLinkOverlay({
    super.key,
    required this.controller,
    required this.searchProvider,
    this.onSelected,
    this.maxSuggestions = 10,
    this.backgroundColor = const Color(0xFF252526),
    this.textStyle = const TextStyle(color: Color(0xFFD4D4D4), fontSize: 14),
    this.selectedTextStyle = const TextStyle(
      color: Color(0xFF4EC9B0),
      fontSize: 14,
      fontWeight: FontWeight.bold,
    ),
    this.lineHeight = 21.0,
    this.gutterOffset = 60.0,
    required this.child,
  });

  @override
  State<WikiLinkOverlay> createState() => _WikiLinkOverlayState();
}

class _WikiLinkOverlayState extends State<WikiLinkOverlay> {
  bool _isActive = false;
  String _query = '';
  List<String> _suggestions = [];
  int _selectedIndex = 0;

  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant WikiLinkOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _debounce?.cancel();
    super.dispose();
  }

  void _onControllerChanged() {
    final pos = widget.controller.selection.cursor;
    final line = widget.controller.lineAt(pos.line);

    // Look backwards from cursor for `[[`.
    final beforeCursor = line.substring(0, pos.column);
    final openIdx = beforeCursor.lastIndexOf('[[');
    if (openIdx < 0) {
      if (_isActive) {
        setState(() {
          _isActive = false;
          _suggestions = [];
        });
      }
      return;
    }

    // Check there's no `]]` between `[[` and cursor.
    final between = beforeCursor.substring(openIdx + 2);
    if (between.contains(']]')) {
      if (_isActive) {
        setState(() {
          _isActive = false;
          _suggestions = [];
        });
      }
      return;
    }

    // Extract query (text after `[[`).
    final query = between;
    if (!_isActive || _query != query) {
      _query = query;
      _isActive = true;
      _selectedIndex = 0;
      _debouncedSearch(query);
    }
  }

  void _debouncedSearch(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () async {
      final results = await widget.searchProvider(query);
      if (!mounted) return;
      setState(() {
        _suggestions = results.take(widget.maxSuggestions).toList();
      });
    });
  }

  void _selectSuggestion(String target) {
    // Replace `[[query` with `[[target]]`.
    final pos = widget.controller.selection.cursor;
    final line = widget.controller.lineAt(pos.line);
    final beforeCursor = line.substring(0, pos.column);
    final openIdx = beforeCursor.lastIndexOf('[[');
    if (openIdx < 0) return;

    final start = BufferPosition(pos.line, openIdx);
    widget.controller.selection.setSelection(start, pos);
    widget.controller.insertText('[[$target]]');

    setState(() {
      _isActive = false;
      _suggestions = [];
    });

    widget.onSelected?.call(target);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_isActive && _suggestions.isNotEmpty)
          Positioned(
            // Position relative to cursor line — approximate using line
            // height and gutter width from the editor theme.
            left:
                widget.gutterOffset +
                widget.controller.selection.cursor.column * 8.0,
            top:
                (widget.controller.selection.cursor.line + 1) *
                widget.lineHeight,
            child: Container(
              width: 280,
              constraints: const BoxConstraints(maxHeight: 200),
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: _suggestions.length,
                itemBuilder: (context, index) {
                  final suggestion = _suggestions[index];
                  final isSelected = index == _selectedIndex;
                  return GestureDetector(
                    onTap: () => _selectSuggestion(suggestion),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      color: isSelected
                          ? const Color(0x20FFFFFF)
                          : const Color(0x00000000),
                      child: Text(
                        suggestion,
                        style: isSelected
                            ? widget.selectedTextStyle
                            : widget.textStyle,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
