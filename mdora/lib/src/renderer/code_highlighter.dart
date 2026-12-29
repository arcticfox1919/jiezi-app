/// Regex-based syntax highlighter for fenced code blocks.
///
/// Supports 15 language families (Dart, JS/TS, Python, Java, Rust, Go,
/// C/C++, SQL, JSON, YAML, HTML, CSS, Shell) with a generic C-like
/// fallback for unknown languages.
library;

import 'package:flutter/widgets.dart';

import 'preview_theme.dart';

/// Stateless syntax highlighter that converts source code into a list of
/// coloured [TextSpan] children according to [MdoraPreviewTheme.codeTokenStyles].
class CodeHighlighter {
  const CodeHighlighter._();

  /// Highlights [code] for the given [language].
  ///
  /// Returns a list of [TextSpan] children coloured by token type.
  /// Languages without a dedicated grammar fall back to [_genericRules].
  static List<TextSpan> highlight(
    String code,
    String language,
    MdoraPreviewTheme theme,
  ) {
    final rules = _rulesFor(language.toLowerCase());
    return _tokenize(code, rules, theme);
  }

  // -------------------------------------------------------------------------
  // Tokenizer
  // -------------------------------------------------------------------------

  static List<TextSpan> _tokenize(
    String code,
    List<_HighlightRule> rules,
    MdoraPreviewTheme theme,
  ) {
    final spans = <TextSpan>[];
    int pos = 0;

    TextStyle styleFor(CodeTokenType type) =>
        theme.codeTokenStyles[type] ?? theme.codeBlockStyle;

    while (pos < code.length) {
      _HighlightRule? bestRule;
      RegExpMatch? bestMatch;
      int bestStart = code.length;

      for (final rule in rules) {
        final m = rule.pattern.firstMatch(code.substring(pos));
        if (m != null) {
          final absStart = pos + m.start;
          if (absStart < bestStart ||
              (absStart == bestStart &&
                  bestMatch != null &&
                  m.end > bestMatch.end)) {
            bestRule = rule;
            bestMatch = m;
            bestStart = absStart;
          }
        }
      }

      if (bestMatch == null) {
        spans.add(
          TextSpan(
            text: code.substring(pos),
            style: styleFor(CodeTokenType.plain),
          ),
        );
        break;
      }

      if (bestStart > pos) {
        spans.add(
          TextSpan(
            text: code.substring(pos, bestStart),
            style: styleFor(CodeTokenType.plain),
          ),
        );
      }

      spans.add(
        TextSpan(text: bestMatch.group(0), style: styleFor(bestRule!.type)),
      );

      pos = bestStart + bestMatch.group(0)!.length;
    }

    return spans;
  }

  // -------------------------------------------------------------------------
  // Language dispatch
  // -------------------------------------------------------------------------

  static List<_HighlightRule> _rulesFor(String lang) {
    switch (lang) {
      case 'dart':
        return _dartRules;
      case 'js':
      case 'javascript':
      case 'ts':
      case 'typescript':
        return _jsRules;
      case 'python':
      case 'py':
        return _pythonRules;
      case 'java':
      case 'kotlin':
      case 'kt':
        return _javaRules;
      case 'rust':
      case 'rs':
        return _rustRules;
      case 'json':
        return _jsonRules;
      case 'yaml':
      case 'yml':
        return _yamlRules;
      case 'html':
      case 'xml':
      case 'svg':
        return _htmlRules;
      case 'css':
      case 'scss':
        return _cssRules;
      case 'sh':
      case 'bash':
      case 'shell':
      case 'zsh':
        return _shellRules;
      case 'sql':
        return _sqlRules;
      case 'go':
        return _goRules;
      case 'c':
      case 'cpp':
      case 'c++':
      case 'h':
        return _cRules;
      default:
        return _genericRules;
    }
  }
}

// ---------------------------------------------------------------------------
// Highlight rule
// ---------------------------------------------------------------------------

/// A single highlighting rule: a regex pattern mapped to a [CodeTokenType].
class _HighlightRule {
  final RegExp pattern;
  final CodeTokenType type;
  const _HighlightRule(this.pattern, this.type);
}

// ---------------------------------------------------------------------------
// Language rule sets
// ---------------------------------------------------------------------------

final _dartRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(
    RegExp(
      r"'''[\s\S]*?'''|"
      '"""[\\s\\S]*?"""|'
      r"'[^'\\]*'|"
      '"[^"\\\\]*"',
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'@\w+'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:abstract|as|assert|async|await|base|break|case|catch|class|'
      r'const|continue|covariant|default|deferred|do|dynamic|else|enum|'
      r'export|extends|extension|external|factory|false|final|finally|'
      r'for|Function|get|hide|if|implements|import|in|interface|is|late|'
      r'library|mixin|new|null|on|operator|part|required|rethrow|return|'
      r'sealed|set|show|static|super|switch|sync|this|throw|true|try|'
      r'typedef|var|void|when|while|with|yield)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~?]'),
    CodeTokenType.punctuation,
  ),
];

final _jsRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(
    RegExp(
      "`[^`]*`|'[^']*'|"
      '"[^"]*"',
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'@\w+'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:abstract|any|as|async|await|boolean|break|case|catch|class|'
      r'const|constructor|continue|debugger|declare|default|delete|do|else|'
      r'enum|export|extends|false|finally|for|from|function|get|if|'
      r'implements|import|in|instanceof|interface|keyof|let|module|new|'
      r'null|number|of|package|private|protected|public|readonly|return|'
      r'set|static|string|super|switch|this|throw|true|try|type|typeof|'
      r'undefined|var|void|while|with|yield)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~?]|=>'),
    CodeTokenType.punctuation,
  ),
];

final _pythonRules = <_HighlightRule>[
  _HighlightRule(RegExp(r'#.*$', multiLine: true), CodeTokenType.comment),
  _HighlightRule(
    RegExp(
      r'"""[\s\S]*?"""|'
      "'''[\\s\\S]*?'''|"
      r'"[^"]*"|'
      "'[^']*'",
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'@\w+'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:False|None|True|and|as|assert|async|await|break|class|'
      r'continue|def|del|elif|else|except|finally|for|from|global|if|'
      r'import|in|is|lambda|nonlocal|not|or|pass|raise|return|try|'
      r'while|with|yield)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~@]'),
    CodeTokenType.punctuation,
  ),
];

final _javaRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(RegExp(r'"[^"]*"'), CodeTokenType.string),
  _HighlightRule(RegExp(r'@\w+'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:abstract|assert|boolean|break|byte|case|catch|char|class|'
      r'const|continue|default|do|double|else|enum|extends|final|finally|'
      r'float|for|goto|if|implements|import|instanceof|int|interface|'
      r'long|native|new|null|package|private|protected|public|return|'
      r'short|static|strictfp|super|switch|synchronized|this|throw|'
      r'throws|transient|try|void|volatile|while|true|false|var|'
      r'sealed|permits|record|yield)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(
    RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?[dDfFlL]?\b'),
    CodeTokenType.number,
  ),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~?]'),
    CodeTokenType.punctuation,
  ),
];

final _rustRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(RegExp(r'"[^"]*"'), CodeTokenType.string),
  _HighlightRule(RegExp(r'#!?\[[\w\s,()]*\]'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:as|async|await|break|const|continue|crate|dyn|else|enum|'
      r'extern|false|fn|for|if|impl|in|let|loop|match|mod|move|mut|'
      r'pub|ref|return|self|Self|static|struct|super|trait|true|type|'
      r'unsafe|use|where|while|yield)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(
    RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?(_?\w)?\b'),
    CodeTokenType.number,
  ),
  _HighlightRule(RegExp(r'\b\w+(?=\s*[(<])'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~?]|->|=>'),
    CodeTokenType.punctuation,
  ),
];

final _jsonRules = <_HighlightRule>[
  _HighlightRule(RegExp(r'"[^"]*"\s*(?=:)'), CodeTokenType.attribute),
  _HighlightRule(RegExp(r'"[^"]*"'), CodeTokenType.string),
  _HighlightRule(RegExp(r'\b(?:true|false|null)\b'), CodeTokenType.keyword),
  _HighlightRule(
    RegExp(r'-?\b\d+\.?\d*([eE][+-]?\d+)?\b'),
    CodeTokenType.number,
  ),
  _HighlightRule(RegExp(r'[{}()\[\]:,]'), CodeTokenType.punctuation),
];

final _yamlRules = <_HighlightRule>[
  _HighlightRule(RegExp(r'#.*$', multiLine: true), CodeTokenType.comment),
  _HighlightRule(
    RegExp(
      r'"[^"]*"|'
      "'[^']*'",
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(
    RegExp(r'\b(?:true|false|null|yes|no)\b'),
    CodeTokenType.keyword,
  ),
  _HighlightRule(
    RegExp(r'^[\w.-]+(?=\s*:)', multiLine: true),
    CodeTokenType.attribute,
  ),
  _HighlightRule(RegExp(r'-?\b\d+\.?\d*\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'[:|\->\[\]{}]'), CodeTokenType.punctuation),
];

final _htmlRules = <_HighlightRule>[
  _HighlightRule(RegExp(r'<!--[\s\S]*?-->'), CodeTokenType.comment),
  _HighlightRule(
    RegExp(
      r'"[^"]*"|'
      "'[^']*'",
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'\b\w+(?==)'), CodeTokenType.attribute),
  _HighlightRule(RegExp(r'</?[\w-]+|/?>'), CodeTokenType.keyword),
  _HighlightRule(RegExp(r'&\w+;'), CodeTokenType.number),
];

final _cssRules = <_HighlightRule>[
  _HighlightRule(RegExp(r'/\*[\s\S]*?\*/'), CodeTokenType.comment),
  _HighlightRule(
    RegExp(
      r'"[^"]*"|'
      "'[^']*'",
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'#[\da-fA-F]{3,8}\b'), CodeTokenType.number),
  _HighlightRule(
    RegExp(r'-?\b\d+\.?\d*(px|em|rem|%|vh|vw|s|ms)?\b'),
    CodeTokenType.number,
  ),
  _HighlightRule(RegExp(r'[\w-]+(?=\s*:)'), CodeTokenType.attribute),
  _HighlightRule(RegExp(r'[.#][\w-]+'), CodeTokenType.type),
  _HighlightRule(RegExp(r'@\w+'), CodeTokenType.keyword),
  _HighlightRule(RegExp(r'[{}();:,>~+]'), CodeTokenType.punctuation),
];

final _shellRules = <_HighlightRule>[
  _HighlightRule(RegExp(r'#.*$', multiLine: true), CodeTokenType.comment),
  _HighlightRule(
    RegExp(
      r'"[^"]*"|'
      "'[^']*'",
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'\$\{?\w+\}?'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:if|then|else|elif|fi|for|while|do|done|case|esac|in|'
      r'function|return|exit|local|export|source|alias|unset|readonly|'
      r'shift|break|continue|declare|typeset|eval|exec|trap)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b\d+\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'[|&;><(){}\[\]!]'), CodeTokenType.punctuation),
];

final _sqlRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'--.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(RegExp(r"'[^']*'"), CodeTokenType.string),
  _HighlightRule(
    RegExp(
      r'\b(?:SELECT|FROM|WHERE|INSERT|UPDATE|DELETE|CREATE|ALTER|DROP|'
      r'TABLE|INDEX|VIEW|JOIN|INNER|LEFT|RIGHT|OUTER|FULL|ON|AND|OR|'
      r'NOT|IN|IS|NULL|AS|ORDER|BY|GROUP|HAVING|LIMIT|OFFSET|UNION|'
      r'ALL|DISTINCT|INTO|VALUES|SET|BEGIN|COMMIT|ROLLBACK|PRIMARY|'
      r'KEY|FOREIGN|REFERENCES|CONSTRAINT|DEFAULT|CHECK|UNIQUE|'
      r'EXISTS|BETWEEN|LIKE|CASE|WHEN|THEN|ELSE|END|ASC|DESC|'
      r'COUNT|SUM|AVG|MIN|MAX|CAST|COALESCE|IF|ELSE)\b',
      caseSensitive: false,
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'-?\b\d+\.?\d*\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(RegExp(r'[();,.*=<>!]'), CodeTokenType.punctuation),
];

final _goRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(RegExp(r'`[^`]*`|"[^"]*"'), CodeTokenType.string),
  _HighlightRule(
    RegExp(
      r'\b(?:break|case|chan|const|continue|default|defer|else|'
      r'fallthrough|for|func|go|goto|if|import|interface|map|'
      r'package|range|return|select|struct|switch|type|var|'
      r'true|false|nil|iota)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~]|:='),
    CodeTokenType.punctuation,
  ),
];

final _cRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(RegExp(r'"[^"]*"'), CodeTokenType.string),
  _HighlightRule(RegExp(r'#\s*\w+'), CodeTokenType.attribute),
  _HighlightRule(
    RegExp(
      r'\b(?:auto|break|case|char|const|continue|default|do|double|'
      r'else|enum|extern|float|for|goto|if|inline|int|long|register|'
      r'return|short|signed|sizeof|static|struct|switch|typedef|union|'
      r'unsigned|void|volatile|while|class|namespace|template|typename|'
      r'public|private|protected|virtual|override|nullptr|true|false|'
      r'throw|try|catch|new|delete|using|bool|auto)\b',
    ),
    CodeTokenType.keyword,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(
    RegExp(r'\b\d+\.?\d*([eE][+-]?\d+)?[uUlLfF]?\b'),
    CodeTokenType.number,
  ),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~?]|->|::'),
    CodeTokenType.punctuation,
  ),
];

final _genericRules = <_HighlightRule>[
  _HighlightRule(
    RegExp(r'//.*$|#.*$|/\*[\s\S]*?\*/', multiLine: true),
    CodeTokenType.comment,
  ),
  _HighlightRule(
    RegExp(
      r'"[^"]*"|'
      "'[^']*'|`[^`]*`",
    ),
    CodeTokenType.string,
  ),
  _HighlightRule(RegExp(r'\b[A-Z]\w*\b'), CodeTokenType.type),
  _HighlightRule(RegExp(r'-?\b\d+\.?\d*\b'), CodeTokenType.number),
  _HighlightRule(RegExp(r'\b\w+(?=\s*\()'), CodeTokenType.function),
  _HighlightRule(
    RegExp(r'[{}()\[\];:,.<>!=+\-*/%&|^~?]'),
    CodeTokenType.punctuation,
  ),
];
