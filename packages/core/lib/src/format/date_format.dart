import 'package:intl/intl.dart';

/// Localized date rendering: the only place dates become user-visible
/// text (MVVM audit A10; the date counterpart of AppNumberFormat).
abstract final class AppDateFormat {
  /// Short day-month, e.g. "28 Nov" / "٢٨ نوفمبر".
  static String dayMonth(DateTime date, String languageCode) =>
      DateFormat('d MMM', languageCode).format(date);
}
