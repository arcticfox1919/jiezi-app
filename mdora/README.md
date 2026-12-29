# mdora

A high-performance Markdown editor engine for Flutter.

Built from scratch with a custom `RenderBox`, virtual-scrolling `SliverList`,
and `DeltaTextInputClient` IME bridge — no `TextField`, no `flutter_markdown`.

## Features

- **Custom rendering engine** — each line is a `RenderBox` with syntax
  highlighting via a 17-token-type line tokenizer
- **Incremental block parser** — full re-parse on first load, O(changed) on edits
- **Background isolate** — documents >1000 lines are parsed off the main thread
- **IME support** — `DeltaTextInputClient` for CJK composing and emoji
- **WikiLink syntax** — `[[target|display]]` with pluggable autocomplete
- **Asset URI resolver** — `jiezi://asset/{id}` scheme for linked media
- **Undo/redo** — operation merging with 300 ms window, 500-deep stack
- **Split view** — responsive layout (draggable ≥900 px, 50/50, tab <600 px)
- **Toolbar** — bold, italic, strikethrough, code, heading, lists, quote, link
- **Dark / light themes** — editor and preview themes with factory constructors
- **Zero dependencies beyond Flutter** — only `markdown` for preview parsing

## Architecture

```
Core (pure Dart)          Editor Engine (Flutter)
  models.dart               selection_manager.dart
  line_buffer.dart          undo_redo_manager.dart
  block_parser.dart         editor_controller.dart
  line_tokenizer.dart       input_handler.dart
  wiki_link_syntax.dart     theme.dart
  asset_uri_resolver.dart   render_line_editor.dart
  background_parser.dart    line_editor_widget.dart
                            ime_client.dart

Renderer                  Widgets (public API)
  preview_theme.dart        mdora_editor.dart
  render_engine.dart        mdora_preview.dart
  block_builders.dart       scroll_sync_controller.dart
  inline_span_builder.dart  mdora_split_view.dart
  preview_list.dart         mdora_toolbar.dart
  editor_controller_      wiki_link_overlay.dart
    provider.dart
```

## Getting started

```yaml
dependencies:
  mdora:
    path: ../mdora  # or a git/pub reference
```

## Usage

```dart
import 'package:flutter/widgets.dart';
import 'package:mdora/mdora.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final MdoraEditorController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MdoraEditorController(text: '# Hello\n\nWorld');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MdoraSplitView(
      controller: _controller,
      editorTheme: MdoraTheme.dark(),
      previewTheme: MdoraPreviewTheme.dark(),
      onWikiLinkTap: (target) => print('Navigate to $target'),
    );
  }
}
```

See the full example in [`example/mdora_example.dart`](example/mdora_example.dart).

## Testing

```bash
flutter test
```

206 tests covering core parsing, editor engine, renderer, and background
isolate logic.

## License

Part of the Jiezi Cloud project.
