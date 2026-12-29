import 'package:flutter/material.dart';
import 'package:mdora/mdora.dart';

void main() {
  runApp(const MdoraExampleApp());
}

/// Root application widget.
class MdoraExampleApp extends StatefulWidget {
  const MdoraExampleApp({super.key});

  @override
  State<MdoraExampleApp> createState() => _MdoraExampleAppState();
}

class _MdoraExampleAppState extends State<MdoraExampleApp> {
  bool _isDark = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mdora Editor',
      debugShowCheckedModeBanner: false,
      theme: _isDark ? ThemeData.dark() : ThemeData.light(),
      home: _HomePage(
        isDark: _isDark,
        onThemeToggle: () => setState(() => _isDark = !_isDark),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Home page — tabbed: Split View / Editor Only / Preview Only
// ---------------------------------------------------------------------------

class _HomePage extends StatefulWidget {
  final bool isDark;
  final VoidCallback onThemeToggle;

  const _HomePage({required this.isDark, required this.onThemeToggle});

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  late final MdoraEditorController _controller;
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    _controller = MdoraEditorController(text: _sampleMarkdown);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  MdoraTheme get _editorTheme =>
      widget.isDark ? MdoraTheme.dark() : MdoraTheme.light();

  MdoraPreviewTheme get _previewTheme =>
      widget.isDark ? MdoraPreviewTheme.dark() : MdoraPreviewTheme.light();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.isDark
          ? const Color(0xFF1E1E1E)
          : const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('Mdora Editor'),
        actions: [
          IconButton(
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
            tooltip: 'Toggle theme',
            onPressed: widget.onThemeToggle,
          ),
          _buildDocInfoButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Row(
            children: [
              _tabButton('Split View', 0),
              _tabButton('Editor', 1),
              _tabButton('Preview', 2),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // Formatting toolbar.
          MdoraToolbar(
            controller: _controller,
            backgroundColor: widget.isDark
                ? const Color(0xFF2D2D2D)
                : const Color(0xFFE0E0E0),
            iconColor: widget.isDark
                ? const Color(0xFFD4D4D4)
                : const Color(0xFF333333),
          ),
          // Main content.
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _tabButton(String label, int index) {
    final isActive = _currentTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isActive ? const Color(0xFF4EC9B0) : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (_currentTab) {
      case 0:
        return _buildSplitView();
      case 1:
        return _buildEditorOnly();
      case 2:
        return _buildPreviewOnly();
      default:
        return _buildSplitView();
    }
  }

  Widget _buildSplitView() {
    return WikiLinkOverlay(
      controller: _controller,
      searchProvider: _searchWikiLinks,
      onSelected: (target) {
        debugPrint('WikiLink selected: $target');
      },
      lineHeight: _editorTheme.baseStyle.height != null
          ? (_editorTheme.baseStyle.fontSize ?? 14) *
                _editorTheme.baseStyle.height!
          : 21.0,
      gutterOffset: _editorTheme.gutterWidth + _editorTheme.gutterPadding,
      child: MdoraSplitView(
        controller: _controller,
        editorTheme: _editorTheme,
        previewTheme: _previewTheme,
        onLinkTap: (url) => debugPrint('Link tapped: $url'),
        onWikiLinkTap: (target) => debugPrint('WikiLink tapped: $target'),
      ),
    );
  }

  Widget _buildEditorOnly() {
    return WikiLinkOverlay(
      controller: _controller,
      searchProvider: _searchWikiLinks,
      lineHeight: _editorTheme.baseStyle.height != null
          ? (_editorTheme.baseStyle.fontSize ?? 14) *
                _editorTheme.baseStyle.height!
          : 21.0,
      gutterOffset: _editorTheme.gutterWidth + _editorTheme.gutterPadding,
      child: MdoraEditor(
        controller: _controller,
        theme: _editorTheme,
        autofocus: true,
      ),
    );
  }

  Widget _buildPreviewOnly() {
    return MdoraPreview(
      controller: _controller,
      theme: _previewTheme,
      onLinkTap: (url) => debugPrint('Link tapped: $url'),
      onWikiLinkTap: (target) => debugPrint('WikiLink tapped: $target'),
    );
  }

  Widget _buildDocInfoButton() {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final lines = _controller.lineCount;
        final chars = _controller.text.length;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            child: Text(
              '$lines lines · $chars chars${_controller.isDirty ? ' ·' : ''}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        );
      },
    );
  }

  /// Demo WikiLink search provider — returns matching titles.
  Future<List<String>> _searchWikiLinks(String query) async {
    const pages = [
      'Getting Started',
      'Installation Guide',
      'API Reference',
      'Architecture Overview',
      'Block Parser',
      'Line Tokenizer',
      'Editor Controller',
      'Themes',
      'Custom Renderers',
      'WikiLink Syntax',
      'Keyboard Shortcuts',
      'Changelog',
    ];
    if (query.isEmpty) return pages.take(5).toList();
    final lower = query.toLowerCase();
    return pages.where((p) => p.toLowerCase().contains(lower)).toList();
  }
}

// ---------------------------------------------------------------------------
// Sample Markdown content demonstrating all supported syntax
// ---------------------------------------------------------------------------

const _sampleMarkdown = r'''# Mdora Editor — Feature Demo

Welcome to the **mdora** Markdown editor! This sample demonstrates all supported syntax highlighting and preview features.

## Inline Formatting

Here is **bold text**, *italic text*, and ***bold italic*** combined.
You can also use ~~strikethrough~~ and `inline code` spans.

## Links & Images

Standard link: [Flutter Documentation](https://flutter.dev)
Auto-linked image: ![Flutter Logo](https://flutter.dev/images/flutter-logo.svg)

## WikiLinks

Connect your notes with WikiLinks: [[Getting Started]] or [[API Reference|the API docs]].

Type `[[` in the editor to trigger the autocomplete overlay!

## Lists

### Unordered
- First item
- Second item with **bold**
- Third item with `code`

### Ordered
1. Step one
2. Step two
3. Step three

## Block Quote

> "The best way to predict the future is to invent it."
> — *Alan Kay*

## Code Block

```dart
void main() {
  final controller = MdoraEditorController(
    text: '# Hello, Mdora!',
  );
  runApp(MyApp(controller: controller));
}
```

## Table (GFM)

| Feature          | Status |
|------------------|--------|
| Syntax Highlight | ✅     |
| WikiLinks        | ✅     |
| Preview          | ✅     |
| Undo/Redo        | ✅     |
| IME Support      | ✅     |
| Scroll Sync      | ✅     |

## Horizontal Rule

---

## HTML Tags

<details>
<summary>Click to expand</summary>
This is HTML content inside a details tag.
</details>

## Escape Sequences

Escaped characters: \* \[ \] \# \> \~ \` \\

## Keyboard Shortcuts

- **Ctrl+Z** — Undo
- **Ctrl+Shift+Z / Ctrl+Y** — Redo
- **Ctrl+A** — Select All
- **Ctrl+Left/Right** — Word navigation
- **Ctrl+Home/End** — Document start/end
- **Tab** — Insert indent
- Auto-pair: `() [] {} ""`

---

*Enjoy editing with mdora!* 🎉
''';
