import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/components/sync_banner/view/left_behind_sheet.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/data/family/family_repository.dart';
import 'package:hiwiski/data/sync/sync_repository.dart';
import 'package:hiwiski/domain/sync/sync_items.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

/// **What a restore left behind can be told apart and found.** After a restore the
/// list held up to two hundred bare names: not what each was, where it lay, or whose
/// it was — and one entry could only be found by scrolling.
void main() {
  final leftAt = DateTime(2026, 12, 28, 2);

  LeftBehindItem item(
    String id,
    String type,
    String label, {
    String owner = 'anna',
    String? place,
  }) => .new(
    entityType: type,
    entityId: id,
    label: label,
    deleted: false,
    leftAt: leftAt,
    ownerId: owner,
    place: place,
  );

  final items = [
    item('p1', EntityTypes.wikiPage, 'Anleitung 01', owner: 'jonas'),
    item('t1', EntityTypes.todo, 'Schrauben', place: 'Baumarkt'),
    for (int i = 2; i <= 8; i++)
      item(
        'p$i',
        EntityTypes.wikiPage,
        'Anleitung 0$i',
        owner: 'jonas',
        place: 'Haushalt',
      ),
    item('l1', EntityTypes.todoList, 'Baumarkt'),
  ];

  Future<_Sync> open(WidgetTester tester) async {
    final sync = _Sync(items);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionAt(signedInAnna),
          syncRepositoryProvider.overrideWithValue(sync),
          familyRepositoryProvider.overrideWithValue(_Family()),
        ],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showLeftBehindSheet(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return sync;
  }

  testWidgets('the own come first, each with what, where and whose', (
    tester,
  ) async {
    await open(tester);

    final yours = tester.getTopLeft(find.text('Yours')).dy;
    final others = tester.getTopLeft(find.text('From others')).dy;
    expect(tester.getTopLeft(find.text('Schrauben')).dy, lessThan(others));
    expect(tester.getTopLeft(find.text('Baumarkt').first).dy, lessThan(others));
    expect(
      tester.getTopLeft(find.text('Anleitung 01')).dy,
      greaterThan(others),
    );
    expect(yours, lessThan(others));

    expect(find.text('Task · in Baumarkt'), findsOneWidget);
    expect(find.text('Page · from Jonas'), findsOneWidget);
    expect(find.text('Page · in Haushalt · from Jonas'), findsNWidgets(7));
  });

  testWidgets('a long list can be searched', (tester) async {
    final sync = await open(tester);

    await tester.enterText(find.byType(TextField), 'schrau');
    await tester.pump();
    expect(find.text('Schrauben'), findsOneWidget);
    expect(find.text('Anleitung 01'), findsNothing);
    expect(
      find.text('Yours'),
      findsNothing,
      reason: 'one group needs no heading',
    );

    await tester.tap(find.text('Bring back'));
    await tester.pump();
    expect(sync.brought, equals(['t1']));

    await tester.enterText(find.byType(TextField), 'haushalt');
    await tester.pump();
    expect(find.text('Anleitung 02'), findsOneWidget);
    expect(find.text('Schrauben'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nichts');
    await tester.pump();
    expect(find.text('No entry matches.'), findsOneWidget);
  });
}

class _Sync implements SyncRepository {
  _Sync(this.items);

  final List<LeftBehindItem> items;
  final brought = <String>[];

  @override
  Stream<List<LeftBehindItem>> watchLeftBehind() => .value(items);

  @override
  Future<void> restoreLeftBehind([List<LeftBehindItem>? items]) async {
    brought.addAll([for (final item in items ?? const []) item.entityId]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Family extends NoFamily implements FamilyRepository {
  @override
  Stream<List<Member>> watchMembers() => .value(const [
    Member(
      id: 'anna',
      username: 'anna',
      displayName: 'Anna',
      isAdmin: true,
      colorToken: .blue,
    ),
    Member(
      id: 'jonas',
      username: 'jonas',
      displayName: 'Jonas',
      isAdmin: false,
      colorToken: .green,
    ),
  ]);
}
