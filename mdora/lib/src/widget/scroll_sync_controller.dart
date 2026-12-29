/// Scroll synchronisation between editor and preview.
///
/// Maps scroll progress from the editor to the preview (and vice
/// versa) using a proportional approach based on block line ranges.
library;

import 'package:flutter/widgets.dart';

/// Synchronises scroll positions between two [ScrollController]s.
///
/// Uses a simple proportional mapping: when the source scrolls to
/// X% of its max extent, the target scrolls to X% of its max extent.
/// Uses [jumpTo] with a guard flag to avoid feedback loops between
/// the two controllers.
class ScrollSyncController {
  final ScrollController editorController;
  final ScrollController previewController;

  bool _syncing = false;

  /// Tracks which pane the user is actively scrolling so the other
  /// pane does not compete for control.
  _SyncSource? _activeSource;

  /// Cooldown timestamp — ignore events from the *other* pane for a
  /// short period after a sync to prevent residual scroll events
  /// from triggering reverse sync.
  int _cooldownUntil = 0;

  static const int _cooldownMs = 80;

  ScrollSyncController({
    required this.editorController,
    required this.previewController,
  });

  /// Begin listening from both controllers.
  void attach() {
    editorController.addListener(_onEditorScroll);
    previewController.addListener(_onPreviewScroll);
  }

  /// Stop listening.
  void detach() {
    editorController.removeListener(_onEditorScroll);
    previewController.removeListener(_onPreviewScroll);
  }

  void _onEditorScroll() {
    if (_syncing) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_activeSource == _SyncSource.preview && now < _cooldownUntil) return;
    _activeSource = _SyncSource.editor;
    _syncTo(editorController, previewController);
  }

  void _onPreviewScroll() {
    if (_syncing) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_activeSource == _SyncSource.editor && now < _cooldownUntil) return;
    _activeSource = _SyncSource.preview;
    _syncTo(previewController, editorController);
  }

  void _syncTo(ScrollController from, ScrollController to) {
    if (!from.hasClients || !to.hasClients) return;
    final fromMax = from.position.maxScrollExtent;
    final toMax = to.position.maxScrollExtent;
    if (fromMax <= 0 || toMax <= 0) return;

    final ratio = from.offset / fromMax;
    final targetOffset = (ratio * toMax).clamp(0.0, toMax);

    // Use jumpTo (synchronous) and guard with _syncing flag to
    // prevent the listener on [to] from firing back.
    _syncing = true;
    to.jumpTo(targetOffset);
    _syncing = false;

    // Set cooldown so residual scroll events from the target pane
    // do not immediately reverse the sync direction.
    _cooldownUntil = DateTime.now().millisecondsSinceEpoch + _cooldownMs;
  }
}

enum _SyncSource { editor, preview }
