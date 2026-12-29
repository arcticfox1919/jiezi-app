/// Localizable strings for the mdora editor.
///
/// All user-facing labels are centralised here. Consumers provide a
/// custom [MdoraLocalizations] instance to translate the UI.
library;

/// Holds all user-facing strings used by mdora widgets.
///
/// Create a subclass or use the constructor to supply translations.
/// The default instance provides English strings.
class MdoraLocalizations {
  /// Label for the "Undo" context menu item.
  final String undo;

  /// Label for the "Redo" context menu item.
  final String redo;

  // -- Context menu --
  /// Label for the "Cut" context menu item.
  final String cut;

  /// Label for the "Copy" context menu item.
  final String copy;

  /// Label for the "Paste" context menu item.
  final String paste;

  /// Label for the "Select All" context menu item.
  final String selectAll;

  // -- Toolbar --
  /// Tooltip for the Bold toolbar button.
  final String bold;

  /// Tooltip for the Italic toolbar button.
  final String italic;

  /// Tooltip for the Strikethrough toolbar button.
  final String strikethrough;

  /// Tooltip for the Inline Code toolbar button.
  final String inlineCode;

  /// Tooltip for the Heading toolbar button.
  final String heading;

  /// Tooltip for the Bullet List toolbar button.
  final String bulletList;

  /// Tooltip for the Numbered List toolbar button.
  final String numberedList;

  /// Tooltip for the Quote toolbar button.
  final String quote;

  /// Tooltip for the Link toolbar button.
  final String link;

  // -- Status bar --
  /// Format string for line/column indicator.
  /// Use `{line}` and `{col}` as placeholders.
  final String lineCol;

  /// Format string for total line count.
  /// Use `{n}` as placeholder.
  final String linesCount;

  /// Format string for word count.
  /// Use `{n}` as placeholder.
  final String wordsCount;

  /// Format string for character count.
  /// Use `{n}` as placeholder.
  final String charsCount;

  /// Language indicator label.
  final String languageLabel;

  // -- Split view --
  /// Tab label for the editor pane.
  final String editorTab;

  /// Tab label for the preview pane.
  final String previewTab;

  // -- Code block --
  /// Tooltip for the copy button in code blocks.
  final String copyCode;

  /// Label shown after copying code.
  final String copied;

  // -- Find & Replace --
  /// Placeholder for the Find input field.
  final String findPlaceholder;

  /// Placeholder for the Replace input field.
  final String replacePlaceholder;

  /// Tooltip for the "Replace" button.
  final String replaceAction;

  /// Tooltip for the "Replace All" button.
  final String replaceAllAction;

  /// Format string for match count indicator.
  /// Use `{current}` and `{total}` as placeholders.
  final String matchCount;

  /// Label shown when no matches are found.
  final String noMatches;

  /// Creates a [MdoraLocalizations] with the given strings.
  ///
  /// All parameters default to English.
  const MdoraLocalizations({
    this.undo = 'Undo',
    this.redo = 'Redo',
    this.cut = 'Cut',
    this.copy = 'Copy',
    this.paste = 'Paste',
    this.selectAll = 'Select All',
    this.bold = 'Bold',
    this.italic = 'Italic',
    this.strikethrough = 'Strikethrough',
    this.inlineCode = 'Inline Code',
    this.heading = 'Heading',
    this.bulletList = 'Bullet List',
    this.numberedList = 'Numbered List',
    this.quote = 'Quote',
    this.link = 'Link',
    this.lineCol = 'Ln {line}, Col {col}',
    this.linesCount = '{n} lines',
    this.wordsCount = '{n} words',
    this.charsCount = '{n} chars',
    this.languageLabel = 'Markdown',
    this.editorTab = 'Edit',
    this.previewTab = 'Preview',
    this.copyCode = 'Copy',
    this.copied = 'Copied!',
    this.findPlaceholder = 'Find',
    this.replacePlaceholder = 'Replace',
    this.replaceAction = 'Replace',
    this.replaceAllAction = 'Replace All',
    this.matchCount = '{current} of {total}',
    this.noMatches = 'No matches',
  });

  /// English (default).
  static const en = MdoraLocalizations();

  /// Simplified Chinese.
  static const zhCN = MdoraLocalizations(
    undo: '撤销',
    redo: '重做',
    cut: '剪切',
    copy: '复制',
    paste: '粘贴',
    selectAll: '全选',
    bold: '粗体',
    italic: '斜体',
    strikethrough: '删除线',
    inlineCode: '行内代码',
    heading: '标题',
    bulletList: '无序列表',
    numberedList: '有序列表',
    quote: '引用',
    link: '链接',
    lineCol: '行 {line}, 列 {col}',
    linesCount: '{n} 行',
    wordsCount: '{n} 词',
    charsCount: '{n} 字符',
    languageLabel: 'Markdown',
    editorTab: '编辑',
    previewTab: '预览',
    copyCode: '复制',
    copied: '已复制!',
    findPlaceholder: '查找',
    replacePlaceholder: '替换',
    replaceAction: '替换',
    replaceAllAction: '全部替换',
    matchCount: '第 {current} 个，共 {total} 个',
    noMatches: '无匹配',
  );

  /// Formats the line/column indicator.
  String formatLineCol(int line, int col) =>
      lineCol.replaceAll('{line}', '$line').replaceAll('{col}', '$col');

  /// Formats the line count.
  String formatLines(int n) => linesCount.replaceAll('{n}', '$n');

  /// Formats the word count.
  String formatWords(int n) => wordsCount.replaceAll('{n}', '$n');

  /// Formats the character count.
  String formatChars(int n) => charsCount.replaceAll('{n}', '$n');

  /// Formats the match count indicator.
  String formatMatchCount(int current, int total) => matchCount
      .replaceAll('{current}', '$current')
      .replaceAll('{total}', '$total');
}
