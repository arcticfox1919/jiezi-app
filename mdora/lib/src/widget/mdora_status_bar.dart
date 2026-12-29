/// Editor status bar showing cursor info, word/character counts.
///
/// Sits below the editor surface and provides at-a-glance document
/// statistics. Listens to [MdoraEditorController] for live updates.
library;

import 'package:flutter/widgets.dart';

import '../editor/editor_controller.dart';
import '../l10n/mdora_localizations.dart';

/// A status bar that displays cursor position and document statistics.
class MdoraStatusBar extends StatefulWidget {
  /// The editor controller to observe.
  final MdoraEditorController controller;

  /// Background colour.
  final Color backgroundColor;

  /// Text style for status items.
  final TextStyle textStyle;

  /// Height of the status bar.
  final double height;

  /// Localizable strings.
  final MdoraLocalizations localizations;

  const MdoraStatusBar({
    super.key,
    required this.controller,
    this.backgroundColor = const Color(0xFF1E1E1E),
    this.textStyle = const TextStyle(fontSize: 12, color: Color(0xFF858585)),
    this.height = 24,
    this.localizations = const MdoraLocalizations(),
  });

  @override
  State<MdoraStatusBar> createState() => _MdoraStatusBarState();
}

class _MdoraStatusBarState extends State<MdoraStatusBar> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant MdoraStatusBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cursor = widget.controller.selection.cursor;
    final text = widget.controller.text;
    final charCount = text.length;
    final wordCount = _countWords(text);
    final lineCount = widget.controller.lineCount;
    final l10n = widget.localizations;

    return Semantics(
      label:
          l10n.formatLineCol(cursor.line + 1, cursor.column + 1) +
          ', '
              '${l10n.formatLines(lineCount)}, '
              '${l10n.formatWords(wordCount)}, '
              '${l10n.formatChars(charCount)}',
      liveRegion: true,
      child: Container(
        height: widget.height,
        color: widget.backgroundColor,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Text(
              l10n.formatLineCol(cursor.line + 1, cursor.column + 1),
              style: widget.textStyle,
            ),
            const SizedBox(width: 16),
            Text(l10n.formatLines(lineCount), style: widget.textStyle),
            const SizedBox(width: 16),
            Text(l10n.formatWords(wordCount), style: widget.textStyle),
            const SizedBox(width: 16),
            Text(l10n.formatChars(charCount), style: widget.textStyle),
            const Spacer(),
            Text(l10n.languageLabel, style: widget.textStyle),
          ],
        ),
      ),
    );
  }

  static int _countWords(String text) {
    if (text.trim().isEmpty) return 0;
    // Match sequences of non-whitespace characters.
    return RegExp(r'\S+').allMatches(text).length;
  }
}
