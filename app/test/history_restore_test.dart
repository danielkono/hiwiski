import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/components/history/history_view_model.dart';
import 'package:hiwiski/components/history/view/history_section.dart';
import 'package:hiwiski/core/api/generated/export.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/domain/common/history_rows.dart';
import 'package:hiwiski/domain/common/item_ref.dart';
import 'package:material_ui/material_ui.dart';

/// **A task brought back from the trash reads "restored".** Its history read
/// "reopened, changed: Amount, Assigned, Column, Text, Due …": the restore is sent
/// with every field, for the devices that kept only its tombstone.
void main() {
  testWidgets('the change after a delete is the restore', (tester) async {
    final l = lookupL(const Locale('en'));
    HistoryEntry entry(int seq, HistoryEntryOp op) => .new(
      seq: seq,
      at: DateTime(2026, 12, 27, 18, seq),
      op: op,
      fields: op == .delete
          ? const []
          : const ['amount', 'assignees', 'columnId', 'status', 'title'],
      status: .open,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyViewModelProvider.overrideWith2(
            (_) => _FixedHistory([
              HistoryRow.change(entry(3, .upsert)),
              HistoryRow.change(entry(2, .delete)),
            ]),
          ),
        ],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: const Scaffold(
            // Created before the history reaches back: no row is its creation.
            body: HistorySection(
              item: ItemRef.todo('019b76da-a800-7000-8000-000000000000'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining(l.historyRestored), findsOneWidget);
    expect(find.textContaining(l.historyReopened), findsNothing);
  });
}

class _FixedHistory extends HistoryViewModel {
  _FixedHistory(this._rows);

  final List<HistoryRow> _rows;

  @override
  Future<HistoryState> build(ItemRef item) async => HistoryState(
    history: History(
      reachesBack: DateTime(2026, 7, 25),
      entries: [for (final row in _rows) ?row.entry],
    ),
    members: const [],
    rows: _rows,
  );
}
