/// Standalone read-only Markdown preview widget.
///
/// Wraps [MdoraPreviewList] with a simpler API that takes a
/// [MdoraEditorController] directly.
library;

import 'package:flutter/material.dart' show SelectionArea;
import 'package:flutter/widgets.dart';

import '../editor/editor_controller.dart';
import '../renderer/editor_controller_provider.dart';
import '../renderer/preview_list.dart';
import '../renderer/preview_theme.dart';

/// A read-only Markdown preview surface.
///
/// Listens to the [controller]'s block list and renders a virtualized
/// preview via [SliverList].
class MdoraPreview extends StatelessWidget {
  /// The editor controller providing content.
  final MdoraEditorController controller;

  /// The preview theme.
  final MdoraPreviewTheme theme;

  /// Callback when a standard link is tapped.
  final ValueChanged<String>? onLinkTap;

  /// Callback when a WikiLink is tapped.
  final ValueChanged<String>? onWikiLinkTap;

  /// Optional scroll controller (for scroll sync).
  final ScrollController? scrollController;

  const MdoraPreview({
    super.key,
    required this.controller,
    required this.theme,
    this.onLinkTap,
    this.onWikiLinkTap,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: MdoraPreviewList(
        controllerProvider: MdoraEditorControllerProvider(controller),
        theme: theme,
        onLinkTap: onLinkTap,
        onWikiLinkTap: onWikiLinkTap,
        scrollController: scrollController,
      ),
    );
  }
}
