## 0.1.0

### Core
- `LineBuffer` — mutable, line-oriented text storage with change listeners
- `BlockParser` — incremental block-level Markdown parser (10 block types)
- `LineTokenizer` — 17-token-type syntax highlighter with LRU cache
- `WikiLink` parser — `[[target|display]]` syntax
- `AssetUriResolver` — `jiezi://asset/{id}` scheme
- `BackgroundParser` — isolate offloading for large documents (>1000 lines)

### Editor Engine
- `MdoraEditorController` — central hub (buffer, selection, undo/redo, blocks)
- `SelectionManager` — cursor/selection, word/line/doc movement, CJK boundaries
- `UndoRedoManager` — 300 ms merge, 500-deep stack
- `InputHandler` — keyboard shortcuts, auto-pairing brackets/quotes
- `MdoraTheme` — dark/light editor themes
- `RenderLineEditor` — custom `RenderBox` per line with selection/cursor paint
- `LineEditorWidget` — `LeafRenderObjectWidget` wrapper
- `ImeClient` — `DeltaTextInputClient` for CJK/emoji composing

### Renderer
- `MdoraPreviewTheme` — dark/light preview themes
- `MdoraRenderEngine` — builder registry with contentHash caching
- 9 block builders (heading, paragraph, code, lists, quote, break, table)
- `InlineSpanBuilder` — bold, italic, code, links, images, WikiLinks

### Widgets
- `MdoraEditor` — main editor surface with IME, keyboard, cursor blink
- `MdoraPreview` — standalone read-only preview
- `MdoraSplitView` — responsive split (draggable ≥900 px, 50/50, tab <600 px)
- `MdoraToolbar` — 9 formatting actions
- `WikiLinkOverlay` — `[[` triggered autocomplete with debounced async search
- `ScrollSyncController` — proportional editor/preview sync
