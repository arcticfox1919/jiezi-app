/// Block widget builder registry for the preview renderer.
///
/// Maps [MdBlockType] to builder functions that produce a [Widget]
/// from raw line content. Uses contentHash-based caching so unchanged
/// blocks are never rebuilt.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../core/line_buffer.dart';
import '../core/models.dart';
import 'block_builders.dart';
import 'preview_theme.dart';

/// Signature for a block builder.
///
/// [lines] are the raw text lines of the block.
/// [block] is the parsed [MdBlock] metadata.
/// [theme] is the preview theme.
/// [onLinkTap] is an optional callback for link/wiki-link taps.
typedef BlockWidgetBuilderFn =
    Widget Function(
      List<String> lines,
      MdBlock block,
      MdoraPreviewTheme theme, {
      ValueChanged<String>? onLinkTap,
      ValueChanged<String>? onWikiLinkTap,
    });

/// Registry-based render engine for Markdown block preview.
///
/// Each [MdBlockType] is mapped to a [BlockWidgetBuilderFn].
/// The engine caches widgets by [MdBlock.contentHash] so unchanged
/// blocks skip rebuild entirely.
class MdoraRenderEngine {
  final Map<MdBlockType, BlockWidgetBuilderFn> _builders = {};
  final Map<int, Widget> _cache = {};

  /// Recognizers associated with each cached content hash.
  final Map<int, List<GestureRecognizer>> _recognizers = {};

  /// Active recognizer collector set during [build] calls.
  ///
  /// [InlineSpanBuilder] adds recognizers here via [trackRecognizer]
  /// so the engine can dispose them when cache entries are evicted.
  static List<GestureRecognizer>? _activeCollector;

  /// Registers a [GestureRecognizer] for lifecycle tracking.
  ///
  /// Must be called during a [build] call. Safe because Flutter
  /// widget building is single-threaded and synchronous.
  static void trackRecognizer(GestureRecognizer recognizer) {
    _activeCollector?.add(recognizer);
  }

  /// Maximum number of cached widgets before eviction.
  final int maxCacheSize;

  MdoraRenderEngine({this.maxCacheSize = 500}) {
    _registerDefaults();
  }

  /// Registers (or overrides) a builder for [type].
  void register(MdBlockType type, BlockWidgetBuilderFn builder) {
    _builders[type] = builder;
  }

  /// Builds a widget for the given [block].
  ///
  /// Returns a cached widget if the content hash matches.
  Widget build(
    MdBlock block,
    LineBuffer buffer,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    final cached = _cache[block.contentHash];
    if (cached != null) return cached;

    final builder = _builders[block.type] ?? _buildParagraph;
    final lines = _extractLines(buffer, block);

    // Collect recognizers created during this build.
    final collector = <GestureRecognizer>[];
    _activeCollector = collector;

    final widget = RepaintBoundary(
      child: builder(
        lines,
        block,
        theme,
        onLinkTap: onLinkTap,
        onWikiLinkTap: onWikiLinkTap,
      ),
    );

    _activeCollector = null;

    // Evict oldest entries if cache is full.
    if (_cache.length >= maxCacheSize) {
      final keysToRemove = _cache.keys.take(_cache.length ~/ 4).toList();
      for (final key in keysToRemove) {
        _disposeRecognizersFor(key);
        _cache.remove(key);
      }
    }
    _cache[block.contentHash] = widget;
    if (collector.isNotEmpty) {
      _recognizers[block.contentHash] = collector;
    }
    return widget;
  }

  /// Clears the widget cache (e.g., on theme change).
  void clearCache() {
    for (final list in _recognizers.values) {
      for (final r in list) {
        r.dispose();
      }
    }
    _recognizers.clear();
    _cache.clear();
  }

  /// Invalidates specific content hashes.
  void invalidate(Iterable<int> hashes) {
    for (final h in hashes) {
      _disposeRecognizersFor(h);
      _cache.remove(h);
    }
  }

  /// Releases all cached resources. Call from the owning widget's
  /// [State.dispose].
  void dispose() => clearCache();

  void _disposeRecognizersFor(int hash) {
    final list = _recognizers.remove(hash);
    if (list != null) {
      for (final r in list) {
        r.dispose();
      }
    }
  }

  List<String> _extractLines(LineBuffer buffer, MdBlock block) {
    final lines = <String>[];
    for (int i = block.startLine; i <= block.endLine; i++) {
      if (i < buffer.lineCount) lines.add(buffer.lineAt(i));
    }
    return lines;
  }

  // Default builder registrations.
  void _registerDefaults() {
    _builders[MdBlockType.heading] = MdoraBlockBuilders.buildHeading;
    _builders[MdBlockType.paragraph] = _buildParagraph;
    _builders[MdBlockType.codeBlock] = MdoraBlockBuilders.buildCodeBlock;
    _builders[MdBlockType.unorderedList] =
        MdoraBlockBuilders.buildUnorderedList;
    _builders[MdBlockType.orderedList] = MdoraBlockBuilders.buildOrderedList;
    _builders[MdBlockType.blockQuote] = MdoraBlockBuilders.buildBlockQuote;
    _builders[MdBlockType.thematicBreak] =
        MdoraBlockBuilders.buildThematicBreak;
    _builders[MdBlockType.table] = MdoraBlockBuilders.buildTable;
    _builders[MdBlockType.htmlBlock] = _buildParagraph;
    _builders[MdBlockType.blank] = _buildBlank;
  }

  static Widget _buildParagraph(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    return MdoraBlockBuilders.buildParagraph(
      lines,
      block,
      theme,
      onLinkTap: onLinkTap,
      onWikiLinkTap: onWikiLinkTap,
    );
  }

  static Widget _buildBlank(
    List<String> lines,
    MdBlock block,
    MdoraPreviewTheme theme, {
    ValueChanged<String>? onLinkTap,
    ValueChanged<String>? onWikiLinkTap,
  }) {
    return SizedBox(height: theme.blockSpacing);
  }
}
