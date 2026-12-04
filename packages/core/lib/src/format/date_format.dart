import 'package:intl/intl.dart';

import 'number_format.dart';

/// Localized date rendering: the only place dates become user-visible
/// text (MVVM audit A10; the date counterpart of AppNumberFormat).
abstract final class AppDateFormat {
  /// Short day-month, e.g. "28 Nov" / "28 نوفمبر".
  static String dayMonth(DateTime date, String languageCode) =>
      DateFormat('d MMM', languageCode).format(date);

  /// Clock time, e.g. "8:02 PM" / "8:02 م" (order tracking step
  /// times, tasks 5.12). Both languages render Western digits (Ali,
  /// 4 Dec), so the result passes through digitsOf and stays as it is.
  static String time(DateTime date, String languageCode) =>
      AppNumberFormat.digitsOf(
        DateFormat.jm(languageCode).format(date),
        languageCode,
      );
}
