import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/components/sync_banner/sync_banner_view_model.dart';
import 'package:hiwiski/components/sync_banner/view/stuck_sheet.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/sync/sync_items.dart';
import 'package:material_ui/material_ui.dart';

/// **A rejected change's text can be read and copied before it is discarded.** A
/// page's text, refused after its writer lost access, showed only as the page's
/// name: "Discard all" took the text with it.
void main() {
  OutboxChange change(
    Map<String, Object?> fields, {
    String? label,
    String page = 'p1',
  }) => .new(
    mutationId: 'm${fields.length}',
    entityType: EntityTypes.wikiPage,
    entityId: page,
    op: 'upsert',
    fields: jsonEncode(fields),
    state: 'REJECTED',
    errorCode: 'access.denied',
    attempts: 1,
    createdAt: DateTime(2026, 12, 27, 21, 16),
    label: label,
  );

  test('the texts a person wrote, in order, the empty ones left out', () {
    expect(
      writtenTexts(
        change({
          WireFields.title: 'House',
          WireFields.content: 'Boiler: call before 9.',
          WireFields.description: '  ',
          WireFields.note: 'Key under the mat',
          WireFields.position: 3,
        }),
      ),
      equals(['Boiler: call before 9.', 'Key under the mat']),
    );
    expect(writtenTexts(change({WireFields.title: 'House'})), isEmpty);
  });

  testWidgets('the sheet shows the text and copies all of it', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    const text = 'Boiler: call before 9.\nThe fuse box is in the cellar.';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stuckChangesViewModelProvider.overrideWith(
            () => _Stuck([
              change({WireFields.content: text}, label: 'House'),
              change({}, label: 'Shopping', page: 'p2'),
            ]),
          ),
        ],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showStuckSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('House'), findsOneWidget);
    expect(find.text(text), findsOneWidget);
    // Only a change that carries a text has something to copy.
    expect(find.text('Copy'), findsOneWidget);

    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, equals(text));
    expect(find.text('Copied'), findsOneWidget);
  });
}

class _Stuck extends StuckChangesViewModel {
  _Stuck(this.stuck);

  final List<OutboxChange> stuck;

  @override
  Future<List<OutboxChange>> build() async => stuck;
}
