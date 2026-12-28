import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/link_index.dart';
import 'package:hiwiski/components/links/view/linked_flow.dart';
import 'package:hiwiski/components/links/view/linked_markdown.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/flowing_text.dart';
import 'package:hiwiski/domain/links/link_index.dart';
import 'package:material_ui/material_ui.dart';

/// **A line typed under another stays under it.** The field shows a line break as
/// one; the saved page ran the lines together into one paragraph, as Markdown joins
/// them.
void main() {
  const typed = 'Was liegt am Strand?\nEine Nuschel.';

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    ProviderScope(
      overrides: [linkIndexProvider.overrideWithValue(LinkIndex.from([]))],
      child: MaterialApp(
        theme: HiwiskiTheme.light(),
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        home: Scaffold(body: SizedBox(width: 400, height: 300, child: child)),
      ),
    ),
  );

  testWidgets('on a page', (tester) async {
    await pump(tester, const LinkedMarkdown(data: typed));

    expect(find.text(typed, findRichText: true), findsOneWidget);
  });

  testWidgets('in a note on a pinboard', (tester) async {
    await pump(
      tester,
      LinkedFlow(data: typed, styleSheet: MarkdownStyleSheet()),
    );
    await tester.pump();

    final flow = tester.renderObject<RenderFlowingText>(
      find.byType(FlowingText),
    );
    expect(
      flow.lines.map((line) => line.text.trim()),
      equals(['Was liegt am Strand?', 'Eine Nuschel.']),
    );
  });
}
