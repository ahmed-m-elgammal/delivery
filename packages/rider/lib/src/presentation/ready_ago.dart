import 'package:core/core.dart';

import '../../l10n/rider_localizations.dart';

/// "Ready 12 min ago", from the server clock so a wrong phone clock cannot
/// change it. Null when the bag has no ready time; the card says so.
String? readyAgo(
  RiderLocalizations l10n,
  String locale,
  DateTime? readyAt,
  DateTime now,
) {
  if (readyAt == null) return null;
  final minutes = now.difference(readyAt).inMinutes;
  if (minutes < 1) return l10n.riderReadyJustNow;
  if (minutes < 60) {
    return l10n.riderReadyMinutes(AppNumberFormat.integer(minutes, locale));
  }
  return l10n.riderReadyHours(
    AppNumberFormat.integer(minutes ~/ 60, locale),
    AppNumberFormat.integer(minutes % 60, locale),
  );
}
