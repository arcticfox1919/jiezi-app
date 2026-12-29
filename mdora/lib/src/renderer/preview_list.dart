/// Virtualized Markdown preview using [SliverList].
///
/// Listens to [MdoraEditorController] blocks and rebuilds only
/// visible block widgets inside a [CustomScrollView].
library;

import 'package:flutter/widgets.dart';

import '../core/models.dart';
import 'preview_theme.dart';
import 'render_engine.dart';
import 'editor_controller_provider.dart';

/// A scrollable preview that virtualizes block rendering.
///
/// Only the blocks visible in the viewport are built into widgets.
/// Unchanged blocks are served from the [MdoraRenderEngine] cache.
class MdoraPreviewList extends StatefulWidget {
  /// The editor controller providing blocks and buffer.
  final MdoraEditorControllerProvider controllerProvider;

  /// The preview theme.
  final MdoraPreviewTheme theme;

  /// Callback when a standard Markdown link is tapped.
  final ValueChanged<String>? onLinkTap;

  /// Callback when a WikiLink is tapped.
  final ValueChanged<String>? onWikiLinkTap;

  /// The scroll controller (useful for scroll sync).
  final ScrollController? scrollController;

  const MdoraPreviewList({
    super.key,
    required this.controllerProvider,
    required this.theme,
    this.onLinkTap,
    this.onWikiLinkTap,
    this.scrollController,
  });

  @override
  State<MdoraPreviewList> createState() => _MdoraPreviewListState();
}

class _MdoraPreviewListState extends State<MdoraPreviewList> {
  late final MdoraRenderEngine _engine;
  List<MdBlock> _blocks = [];

  @override
  void initState() {
    super.initState();
    _engine = MdoraRenderEngine();
    _blocks = widget.controllerProvider.controller.blocks;
    widget.controllerProvider.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant MdoraPreviewList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme != widget.theme) {
      _engine.clearCache();
    }
    if (oldWidget.controllerProvider != widget.controllerProvider) {
      oldWidget.controllerProvider.controller.removeListener(
        _onControllerChanged,
      );
      widget.controllerProvider.controller.addListener(_onControllerChanged);
      _blocks = widget.controllerProvider.controller.blocks;
    }
  }

  @override
  void dispose() {
    widget.controllerProvider.controller.removeListener(_onControllerChanged);
    _engine.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final newBlocks = widget.controllerProvider.controller.blocks;
    if (!identical(newBlocks, _blocks)) {
      setState(() {
        _blocks = newBlocks;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Filter out blank blocks for cleaner preview.
    final visibleBlocks = _blocks
        .where((b) => b.type != MdBlockType.blank)
        .toList();

    return Semantics(
      label: 'Markdown preview',
      readOnly: true,
      child: CustomScrollView(
        controller: widget.scrollController,
        slivers: [
          // Top padding.
          const SliverPadding(padding: EdgeInsets.only(top: 16)),
          SliverList.builder(
            itemCount: visibleBlocks.length,
            itemBuilder: (context, index) {
              final block = visibleBlocks[index];
              try {
                return _engine.build(
                  block,
                  widget.controllerProvider.controller.buffer,
                  widget.theme,
                  onLinkTap: widget.onLinkTap,
                  onWikiLinkTap: widget.onWikiLinkTap,
                );
              } catch (_) {
                // Graceful degradation: show raw text on build failure.
                return const SizedBox.shrink();
              }
            },
          ),
          // Bottom padding.
          const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
        ],
      ),
    );
  }
}
