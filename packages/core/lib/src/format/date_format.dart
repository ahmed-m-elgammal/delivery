import 'package:intl/intl.dart';

import 'number_format.dart';

/// Localized date rendering: the only place dates become user-visible
/// text (MVVM audit A10; the date counterpart of AppNumberFormat).
///
/// It prints the wall clock of the DateTime it is given and never converts,
/// on purpose: the backend sends two kinds of time. An instant (order times,
/// a `timestamptz` column) comes through AppInstant.parse, which puts it on
/// the device's clock before it gets here. A Cairo wall-clock value with no
/// offset (the catalog's `next_open_local`, a vendor's opening time) must be
/// printed exactly as sent, because converting it would move that vendor's
/// opening time on a phone set to another zone. Converting here would break
/// the second kind; converting at the parse site fixes the first.
abstract final class AppDateFormat {
  /// Short day-month, e.g. "28 Nov" / "28 نوفمبر" with the day in Western
  /// digits in both languages, like every other figure (Ali, 4 Dec).
  static String dayMonth(DateTime date, String languageCode) =>
      AppNumberFormat.digitsOf(
        DateFormat('d MMM', languageCode).format(date),
        languageCode,
      );

  /// Clock time, e.g. "8:02 PM" / "8:02 م" (order tracking step
  /// times, tasks 5.12). Both languages print Western digits (Ali, 4 Dec),
  /// and intl does not: DateFormat.jm('ar') hands back «٨:٠٢ م», so the result
  /// passes through digitsOf, which rewrites those digits.
  static String time(DateTime date, String languageCode) =>
      AppNumberFormat.digitsOf(
        DateFormat.jm(languageCode).format(date),
        languageCode,
      );
}
