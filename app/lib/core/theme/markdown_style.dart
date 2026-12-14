import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

/// The Markdown style sheet of [theme] — the one `MarkdownStyleSheet.fromTheme`
/// derives, with the same values, built from this app's theme.
///
/// flutter_markdown_plus still builds on the framework's own Material, whose
/// `ThemeData` is a type apart from `material_ui`'s: its `fromTheme` takes none of
/// this app's themes. Left to itself the package reads the framework's theme, which
/// this app never sets, and falls back to a light one — on the dark theme headings
/// and list numbers came out dark on dark. Built here until the package moves to
/// `material_ui`.
MarkdownStyleSheet markdownStyleOf(ThemeData theme) {
  final texts = theme.textTheme;
  final body = texts.bodyMedium ?? const TextStyle();
  return MarkdownStyleSheet(
    a: const TextStyle(color: Colors.blue),
    p: body,
    pPadding: .zero,
    code: body.copyWith(
      backgroundColor: theme.cardTheme.color,
      fontFamily: _monospace,
      fontSize: switch (body.fontSize) {
        final size? => size * 0.85,
        null => null,
      },
    ),
    h1: texts.headlineSmall,
    h1Padding: .zero,
    h2: texts.titleLarge,
    h2Padding: .zero,
    h3: texts.titleMedium,
    h3Padding: .zero,
    h4: texts.bodyLarge,
    h4Padding: .zero,
    h5: texts.bodyLarge,
    h5Padding: .zero,
    h6: texts.bodyLarge,
    h6Padding: .zero,
    em: const TextStyle(fontStyle: .italic),
    strong: const TextStyle(fontWeight: .bold),
    del: const TextStyle(decoration: .lineThrough),
    blockquote: body,
    img: body,
    checkbox: body.copyWith(color: theme.primaryColor),
    blockSpacing: 8,
    listIndent: 24,
    listBullet: body,
    listBulletPadding: const .only(right: 4),
    tableHead: const TextStyle(fontWeight: .w600),
    tableBody: body,
    tableHeadAlign: .center,
    tablePadding: const .only(bottom: 4),
    tableBorder: .all(color: theme.dividerColor),
    tableColumnWidth: const FlexColumnWidth(),
    tableCellsPadding: const .fromLTRB(16, 8, 16, 8),
    tableCellsDecoration: const BoxDecoration(),
    blockquotePadding: const .symmetric(horizontal: 12, vertical: 4),
    blockquoteDecoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: .circular(3),
      // The context is BoxBorder: abstract, a shorthand finds no constructor.
      // ignore: many_lints/prefer_shorthands_with_constructors
      border: Border(
        left: BorderSide(color: theme.colorScheme.primary, width: 3),
      ),
    ),
    codeblockPadding: const .all(8),
    codeblockDecoration: BoxDecoration(
      color: theme.cardTheme.color ?? theme.cardColor,
      borderRadius: .circular(2),
    ),
    horizontalRuleDecoration: BoxDecoration(
      // ignore: many_lints/prefer_shorthands_with_constructors
      border: Border(top: BorderSide(width: 5, color: theme.dividerColor)),
    ),
  );
}

const _monospace = 'monospace';
