/// Responsive split view combining editor and preview.
///
/// - ≥900 px: side-by-side with draggable divider
/// - 600–899 px: 50/50 split (no drag)
/// - <600 px: tab-based switching (Editor / Preview)
library;

import 'package:flutter/widgets.dart';

import '../editor/editor_controller.dart';
import '../editor/theme.dart';
import '../l10n/mdora_localizations.dart';
import '../renderer/preview_theme.dart';
import 'mdora_editor.dart';
import 'mdora_preview.dart';
import 'scroll_sync_controller.dart';

/// A responsive editor + preview split view.
class MdoraSplitView extends StatefulWidget {
  /// The shared editor controller.
  final MdoraEditorController controller;

  /// Editor theme.
  final MdoraTheme editorTheme;

  /// Preview theme.
  final MdoraPreviewTheme previewTheme;

  /// Callback when a standard link is tapped in the preview.
  final ValueChanged<String>? onLinkTap;

  /// Callback when a WikiLink is tapped in the preview.
  final ValueChanged<String>? onWikiLinkTap;

  /// Labels for the tab switcher on narrow screens.
  final String editorTabLabel;
  final String previewTabLabel;

  /// Localizable strings.
  final MdoraLocalizations localizations;

  const MdoraSplitView({
    super.key,
    required this.controller,
    required this.editorTheme,
    required this.previewTheme,
    this.onLinkTap,
    this.onWikiLinkTap,
    this.editorTabLabel = 'Edit',
    this.previewTabLabel = 'Preview',
    this.localizations = const MdoraLocalizations(),
  });

  @override
  State<MdoraSplitView> createState() => _MdoraSplitViewState();
}

class _MdoraSplitViewState extends State<MdoraSplitView> {
  late final ScrollController _editorScroll;
  late final ScrollController _previewScroll;
  late final ScrollSyncController _scrollSync;

  /// Split ratio for the wide layout (0.0–1.0, fraction for editor).
  double _splitRatio = 0.5;

  /// Active tab index for narrow layout (0 = editor, 1 = preview).
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    _editorScroll = ScrollController();
    _previewScroll = ScrollController();
    _scrollSync = ScrollSyncController(
      editorController: _editorScroll,
      previewController: _previewScroll,
    );
    _scrollSync.attach();
  }

  @override
  void dispose() {
    _scrollSync.detach();
    _editorScroll.dispose();
    _previewScroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 900) {
          return _buildWide(constraints);
        } else if (width >= 600) {
          return _buildMedium(constraints);
        } else {
          return _buildNarrow(constraints);
        }
      },
    );
  }

  // ≥900 px — draggable split.
  Widget _buildWide(BoxConstraints constraints) {
    final editorWidth = constraints.maxWidth * _splitRatio;
    return Row(
      children: [
        SizedBox(width: editorWidth, child: _editor),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (details) {
            setState(() {
              _splitRatio =
                  (_splitRatio + details.delta.dx / constraints.maxWidth).clamp(
                    0.2,
                    0.8,
                  );
            });
          },
          child: const SizedBox(width: 6),
        ),
        Expanded(child: _preview),
      ],
    );
  }

  // 600–899 px — fixed 50/50.
  Widget _buildMedium(BoxConstraints constraints) {
    return Row(
      children: [
        Expanded(child: _editor),
        const SizedBox(width: 4),
        Expanded(child: _preview),
      ],
    );
  }

  // <600 px — tab switcher.
  Widget _buildNarrow(BoxConstraints constraints) {
    return Column(
      children: [
        // Tab bar.
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: widget.editorTabLabel,
                selected: _activeTab == 0,
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _activeTab == 0
                              ? const Color(0xFF4EC9B0)
                              : const Color(0x00000000),
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      widget.editorTabLabel,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: _activeTab == 0
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                button: true,
                label: widget.previewTabLabel,
                selected: _activeTab == 1,
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _activeTab == 1
                              ? const Color(0xFF4EC9B0)
                              : const Color(0x00000000),
                          width: 2,
                        ),
                      ),
                    ),
                    child: Text(
                      widget.previewTabLabel,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: _activeTab == 1
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // Active pane.
        Expanded(child: _activeTab == 0 ? _editor : _preview),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Shared sub-widgets
  // ---------------------------------------------------------------------------

  Widget get _editor => MdoraEditor(
    controller: widget.controller,
    theme: widget.editorTheme,
    scrollController: _editorScroll,
    autofocus: true,
  );

  Widget get _preview => MdoraPreview(
    controller: widget.controller,
    theme: widget.previewTheme,
    onLinkTap: widget.onLinkTap,
    onWikiLinkTap: widget.onWikiLinkTap,
    scrollController: _previewScroll,
  );
}
