import 'package:intl/intl.dart';

import 'number_format.dart';

/// Localized date rendering: the only place dates become user-visible
/// text (MVVM audit A10; the date counterpart of AppNumberFormat).
abstract final class AppDateFormat {
  /// Short day-month, e.g. "28 Nov" / "٢٨ نوفمبر".
  static String dayMonth(DateTime date, String languageCode) =>
      DateFormat('d MMM', languageCode).format(date);

  /// Clock time, e.g. "8:02 PM" / "٨:٠٢ م" (order tracking step
  /// times, tasks 5.12). intl's ar clock uses Latin digits, so the
  /// result passes through digitsOf to match the app's Arabic-Indic
  /// convention.
  static String time(DateTime date, String languageCode) =>
      AppNumberFormat.digitsOf(
        DateFormat.jm(languageCode).format(date),
        languageCode,
      );
}
