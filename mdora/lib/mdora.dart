/// mdora — A high-performance Markdown editor engine.
///
/// Provides a line-oriented text buffer, incremental block parser,
/// inline tokenizer, WikiLink syntax support, asset URI resolver,
/// and a custom Flutter rendering engine with IME support.
library;

// ---------------------------------------------------------------------------
// Core (pure Dart)
// ---------------------------------------------------------------------------

// Core data models.
export 'src/core/models.dart';

// Line buffer (mutable, line-oriented text storage).
export 'src/core/line_buffer.dart';

// Incremental block-level Markdown parser.
export 'src/core/block_parser.dart';

// Line-level syntax tokenizer for highlighting.
export 'src/core/line_tokenizer.dart';

// WikiLink [[target|display]] parser.
export 'src/core/wiki_link_syntax.dart';

// Asset URI (jiezi://asset/) resolver.
export 'src/core/asset_uri_resolver.dart';

// Background isolate parser for large documents.
export 'src/core/background_parser.dart';

// ---------------------------------------------------------------------------
// Editor Engine (Flutter)
// ---------------------------------------------------------------------------

// Selection and cursor management.
export 'src/editor/selection_manager.dart';

// Undo/redo with operation merging.
export 'src/editor/undo_redo_manager.dart';

// Central editor controller.
export 'src/editor/editor_controller.dart';

// Keyboard input handler (shortcuts, auto-pairing).
export 'src/editor/input_handler.dart';

// Visual theme configuration.
export 'src/editor/theme.dart';

// Custom RenderBox for a single editor line.
export 'src/editor/render_line_editor.dart';

// LeafRenderObjectWidget wrapping RenderLineEditor.
export 'src/editor/line_editor_widget.dart';

// IME (Input Method Editor) bridge.
export 'src/editor/ime_client.dart';

// ---------------------------------------------------------------------------
// Renderer (block preview)
// ---------------------------------------------------------------------------

// Preview theme configuration.
export 'src/renderer/preview_theme.dart';

// Block render engine with builder registry + caching.
export 'src/renderer/render_engine.dart';

// Block widget builders (heading, paragraph, code, list, etc.).
export 'src/renderer/block_builders.dart';

// Regex-based code syntax highlighter.
export 'src/renderer/code_highlighter.dart';

// Inline span builder for rich text.
export 'src/renderer/inline_span_builder.dart';

// Virtualized preview list (SliverList).
export 'src/renderer/preview_list.dart';

// Controller provider wrapper.
export 'src/renderer/editor_controller_provider.dart';

// ---------------------------------------------------------------------------
// Widgets (public API)
// ---------------------------------------------------------------------------

// Main editor surface.
export 'src/widget/mdora_editor.dart';

// Read-only preview.
export 'src/widget/mdora_preview.dart';

// Editor status bar (cursor position, word count, etc.).
export 'src/widget/mdora_status_bar.dart';

// Scroll sync between editor and preview.
export 'src/widget/scroll_sync_controller.dart';

// Responsive split view (editor + preview).
export 'src/widget/mdora_split_view.dart';

// Formatting toolbar.
export 'src/widget/mdora_toolbar.dart';

// WikiLink autocomplete overlay.
export 'src/widget/wiki_link_overlay.dart';

// Localizable strings.
export 'src/l10n/mdora_localizations.dart';
