import 'package:core/core.dart';

import '../../l10n/settings_localizations.dart';

/// The Order history subtitle, from the date of the customer's newest past
/// order (Ali 123035249: "Last order: 3 days ago").
///
/// Pure and widget-free so it can be unit-tested, and so the plural choice
/// lives in one place: English counts days, Arabic has a dual ("من يومين")
/// and takes a plural noun from 3 to 10 and a singular one from 11 up.
/// The count goes through [AppNumberFormat] because the repo keeps Western
/// digits in both languages.
String lastOrderLabel(
  SettingsLocalizations l10n,
  DateTime lastOrderOn, {
  required DateTime now,
}) {
  final days = _daysBetween(lastOrderOn, now);
  if (days <= 0) return l10n.lastOrderToday;
  if (days == 1) return l10n.lastOrderYesterday;
  if (days == 2) return l10n.lastOrderTwoDaysAgo;
  final count = AppNumberFormat.integer(days, l10n.localeName);
  if (days <= 10) return l10n.lastOrderDaysAgo(count);
  return l10n.lastOrderManyDaysAgo(count);
}

/// Whole calendar days from [from] to [to], on the device's own clock: an
/// order placed at 23:00 yesterday is "yesterday" at 01:00 today, not "today"
/// and not "2 days ago".
int _daysBetween(DateTime from, DateTime to) {
  final start = DateTime(from.year, from.month, from.day);
  final end = DateTime(to.year, to.month, to.day);
  return end.difference(start).inDays;
}
