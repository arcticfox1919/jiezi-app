/// A simple Markdown formatting toolbar.
///
/// Provides buttons for common formatting actions (bold, italic,
/// heading, code, link, list, etc.) that operate on the
/// [MdoraEditorController].
library;

import 'package:flutter/widgets.dart';

import '../core/models.dart';
import '../editor/editor_controller.dart';
import '../l10n/mdora_localizations.dart';

/// A toolbar action entry.
class ToolbarAction {
  /// Display label (tooltip / icon label).
  final String label;

  /// The icon character to display (Unicode symbol).
  final String icon;

  /// Callback when tapped.
  final VoidCallback onTap;

  const ToolbarAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}

/// A formatting toolbar for the mdora editor.
class MdoraToolbar extends StatelessWidget {
  /// The editor controller to operate on.
  final MdoraEditorController controller;

  /// Optional custom actions (replaces defaults if provided).
  final List<ToolbarAction>? actions;

  /// Background colour.
  final Color backgroundColor;

  /// Button text colour.
  final Color iconColor;

  /// Button size.
  final double buttonSize;

  /// Localizable strings.
  final MdoraLocalizations localizations;

  const MdoraToolbar({
    super.key,
    required this.controller,
    this.actions,
    this.backgroundColor = const Color(0xFF2D2D2D),
    this.iconColor = const Color(0xFFD4D4D4),
    this.buttonSize = 36,
    this.localizations = const MdoraLocalizations(),
  });

  @override
  Widget build(BuildContext context) {
    final items = actions ?? _defaultActions();

    return Container(
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: items.map((action) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Semantics(
              button: true,
              label: action.label,
              child: GestureDetector(
                onTap: action.onTap,
                child: SizedBox(
                  width: buttonSize,
                  height: buttonSize,
                  child: Center(
                    child: Text(
                      action.icon,
                      style: TextStyle(
                        color: iconColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<ToolbarAction> _defaultActions() {
    final l10n = localizations;
    return [
      ToolbarAction(
        label: l10n.bold,
        icon: 'B',
        onTap: () => _wrapSelection('**'),
      ),
      ToolbarAction(
        label: l10n.italic,
        icon: 'I',
        onTap: () => _wrapSelection('*'),
      ),
      ToolbarAction(
        label: l10n.strikethrough,
        icon: 'S',
        onTap: () => _wrapSelection('~~'),
      ),
      ToolbarAction(
        label: l10n.inlineCode,
        icon: '`',
        onTap: () => _wrapSelection('`'),
      ),
      ToolbarAction(
        label: l10n.heading,
        icon: 'H',
        onTap: () => _prependLine('# '),
      ),
      ToolbarAction(
        label: l10n.bulletList,
        icon: '•',
        onTap: () => _prependLine('- '),
      ),
      ToolbarAction(
        label: l10n.numberedList,
        icon: '#',
        onTap: () => _prependLine('1. '),
      ),
      ToolbarAction(
        label: l10n.quote,
        icon: '>',
        onTap: () => _prependLine('> '),
      ),
      ToolbarAction(label: l10n.link, icon: '🔗', onTap: () => _insertLink()),
    ];
  }

  void _wrapSelection(String marker) {
    final sel = controller.selection;
    if (sel.hasSelection) {
      final range = sel.selection;
      final text = controller.buffer.textInRange(range);
      controller.insertText('$marker$text$marker');
    } else {
      controller.insertText('$marker$marker');
      // Move cursor between markers.
      final pos = controller.selection.cursor;
      controller.selection.moveTo(
        pos.copyWith(column: pos.column - marker.length),
      );
      controller.markNeedsNotify();
    }
  }

  void _prependLine(String prefix) {
    final line = controller.selection.cursor.line;
    final lineText = controller.lineAt(line);

    // For headings, cycle through levels.
    if (prefix == '# ') {
      final headingMatch = RegExp(r'^(#{1,6})\s').firstMatch(lineText);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final stripped = lineText.substring(headingMatch.end);
        final start = controller.selection.cursor.copyWith(column: 0);
        final end = BufferPosition(line, lineText.length);
        controller.selection.setSelection(start, end);
        if (level >= 6) {
          // Remove heading entirely.
          controller.insertText(stripped);
        } else {
          controller.insertText('${'#' * (level + 1)} $stripped');
        }
        return;
      }
    }

    if (lineText.startsWith(prefix)) return;
    final start = controller.selection.cursor.copyWith(column: 0);
    controller.selection.moveTo(start);
    controller.insertText(prefix);
  }

  void _insertLink() {
    final sel = controller.selection;
    if (sel.hasSelection) {
      final range = sel.selection;
      final text = controller.buffer.textInRange(range);
      controller.insertText('[$text](url)');
    } else {
      controller.insertText('[text](url)');
    }
  }
}
