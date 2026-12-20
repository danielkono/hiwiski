import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/generated/app_localizations.dart';

/// What the start page's header says: the greeting by the time of day and the date
/// above it. The part of a pinboard the start page opens on is chosen under the same
/// header ([BoardPinboardField.over]), so that it is chosen as it will be seen.
({String title, String kicker}) startHeaderOf(
  BuildContext context,
  String name,
) {
  final l = L.of(context);
  final locale = Localizations.localeOf(context).toString();
  return (
    title: _greeting(l, name),
    kicker: DateFormat.yMMMMEEEEd(locale).format(clock.now()),
  );
}

/// "Good morning, Anna" — depending on the time of day.
String _greeting(L l, String name) {
  final hour = clock.now().hour;
  if (hour < 11) return l.homeGreetingMorning(name);
  if (hour < 18) return l.homeGreetingDay(name);
  return l.homeGreetingEvening(name);
}
