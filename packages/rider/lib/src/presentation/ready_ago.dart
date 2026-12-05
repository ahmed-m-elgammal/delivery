import '../../l10n/rider_localizations.dart';

/// "Ready 12 minutes ago", from the server clock so a wrong phone clock cannot
/// change it. Null when the bag has no ready time; the card says so.
String? readyAgo(
  RiderLocalizations l10n,
  DateTime? readyAt,
  DateTime now,
) {
  if (readyAt == null) return null;
  final minutes = now.difference(readyAt).inMinutes;
  if (minutes < 1) return l10n.riderReadyJustNow;
  if (minutes < 60) {
    return l10n.riderReadyAgo(l10n.riderDurationMinutes(minutes));
  }
  final hours = l10n.riderDurationHours(minutes ~/ 60);
  final rest = minutes % 60;
  return l10n.riderReadyAgo(
    rest == 0
        ? hours
        : l10n.riderDurationAnd(hours, l10n.riderDurationMinutes(rest)),
  );
}
