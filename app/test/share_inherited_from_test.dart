import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/data_providers.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/components/sharing/sharing_view_model.dart';
import 'package:hiwiski/components/sharing/view/share_sheet.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_settings.dart';
import 'package:hiwiski/core/sync/entity_codec.dart';
import 'package:hiwiski/core/ui/sync_item_label.dart';
import 'package:hiwiski/data/access/access_repository.dart';
import 'package:hiwiski/domain/common/item_ref.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// **An inherited share names what it comes from, and how far it goes.** The server
/// sends the container's type alone, and every sheet read "inherited from
/// CALENDAR", without a level.
void main() {
  final l = lookupL(const Locale('en'));

  test('the container is named from the device', () async {
    SharedPreferences.setMockInitialValues({});
    final db = HiwiskiDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final access = _Access();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        databaseProvider.overrideWithValue(db),
        localSettingsProvider.overrideWithValue(await LocalSettings.open()),
        deviceTimeZoneProvider.overrideWithValue('Europe/Berlin'),
        sessionAt(signedInAnna),
        familyRepositoryProvider.overrideWithValue(NoFamily()),
        accessRepositoryProvider.overrideWithValue(access),
        ...quietSync,
      ],
    );
    addTearDown(container.dispose);
    await const CalendarCodec().upsert(
      db,
      id: 'c1',
      ownerId: 'jonas',
      version: 1,
      containerId: null,
      entityKey: null,
      fields: {WireFields.name: 'Familie'},
    );
    access.from = 'c1';

    final item = sharingViewModelProvider(const ItemRef.event('e1'));
    container.listen(item, (_, _) {});
    final state = await container.read(item.future);

    expect(state.inheritedFrom, equals('Familie'));
    expect(
      inheritedShareNote(
        l,
        .write,
        from: state.inheritedFrom,
        fromType: EntityTypes.calendar,
      ),
      equals('write · inherited from Familie'),
    );
  });

  test('without it, its kind in words — never the code', () {
    expect(
      inheritedShareNote(l, .read, from: null, fromType: EntityTypes.calendar),
      equals('read · inherited from the calendar'),
    );
    expect(
      inheritedShareNote(l, .check, from: null, fromType: 'SOMETHING_NEW'),
      equals('tick off · inherited'),
    );
  });

  // A start page's tile is labelled by its kind's code: "CALENDAR_WEEK" stood in the
  // list of what was refused.
  test('a refused tile is named by its kind', () {
    expect(
      syncItemLabel(l, EntityTypes.widget, 'CALENDAR_WEEK'),
      equals(l.widgetCalendarWeek),
    );
    expect(
      syncItemLabel(l, EntityTypes.widget, 'SOMETHING_NEW'),
      equals('SOMETHING_NEW'),
    );
  });
}

class _Access implements AccessRepository {
  String from = '';

  @override
  Stream<ShareSheet> watchShareSheet(ItemRef target) => .value(
    ShareSheet(
      itemType: target.type,
      itemId: target.id,
      mayEdit: false,
      entries: const [
        ShareEntry(
          subjectType: .group,
          subjectId: 'g1',
          level: .write,
          source: .inherited,
        ),
      ],
      inheritedFromType: EntityTypes.calendar,
      inheritedFromId: from,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
