import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/theme/hiwiski_metrics.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/core/ui/week_timeline.dart';
import 'package:hiwiski/domain/calendar/calendar_items.dart';
import 'package:hiwiski/domain/calendar/occurrence.dart';
import 'package:material_ui/material_ui.dart';

/// **Events side by side in a narrow day show no broken letters.** Three at the same
/// time in a day of the start page's week each kept a sliver, and their titles
/// broke into a letter a line ("R", "a"). Such a block now shows only its color;
/// a screen reader still hears its title.
void main() {
  final days = [for (int i = 0; i < 7; i++) DateTime(2026, 10, 12 + i)];

  Occurrence at(String id, String title, int hour) => .new(
    event: CalendarEvent(
      id: id,
      ownerId: 'anna',
      version: 1,
      tags: '',
      calendarId: 'c1',
      title: title,
      timeForm: 'TIMED',
      exceptions: '',
      attendees: '',
    ),
    start: DateTime(2026, 10, 12, hour),
    end: DateTime(2026, 10, 12, hour + 1),
    allDay: false,
  );

  Future<void> pump(WidgetTester tester, List<Occurrence> occurrences) async {
    tester.view.physicalSize = const Size(400, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: HiwiskiTheme.light(),
        localizationsDelegates: L.localizationsDelegates,
        supportedLocales: L.supportedLocales,
        locale: const Locale('de'),
        home: Scaffold(
          body: WeekTimeline(
            days: days,
            occurrences: occurrences,
            calendars: const {},
            height: HiwiskiMetrics.weekTimelineHeight,
            kiosk: true,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('three at once keep their color, not letters', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, [
      at('e1', 'Raclette', 18),
      at('e2', 'Sauna', 18),
      at('e3', 'Wurst', 18),
    ]);

    for (final title in ['Raclette', 'Sauna', 'Wurst']) {
      expect(find.textContaining(title), findsNothing, reason: title);
      expect(find.bySemanticsLabel(RegExp(title)), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('one alone shows its title', (tester) async {
    await pump(tester, [at('e1', 'Raclette', 18)]);

    expect(find.textContaining('Raclette'), findsOneWidget);
  });
}
