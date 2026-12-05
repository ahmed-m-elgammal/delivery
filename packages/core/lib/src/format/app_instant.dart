/// Reading a backend timestamp as the device's wall clock.
///
/// A `timestamptz` column leaves Postgres as an ISO 8601 instant with an
/// offset (`2026-12-05T05:24:00+00:00`, sometimes written `...Z`).
/// `DateTime.parse` keeps that moment in UTC, and AppDateFormat prints the
/// wall clock of whatever DateTime it is given, so an instant printed
/// straight from the wire shows UTC time: an order placed at 07:24 in Cairo
/// (UTC+2) read "5:24 AM" on the order screen (order af107049, 5 Dec 2026).
///
/// Every instant the app reads therefore goes through [AppInstant.parse],
/// which returns the same moment on the device's clock. A wall-clock value
/// the backend already sends in Cairo time (the catalog's `next_open_local`)
/// is not an instant: it is parsed as it is, and nothing converts it.
abstract final class AppInstant {
  /// [value] as the same moment on the device's clock, or null when it is
  /// missing or not a timestamp.
  static DateTime? parse(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal();
  }
}
