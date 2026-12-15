import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(initializeDateFormatting);

  test('time renders locale clocks (tasks 5.12 step times)', () {
    final at = DateTime(2025, 12, 2, 20, 2);
    expect(AppDateFormat.time(at, 'en'), '8:02\u202FPM');
    expect(AppDateFormat.time(at, 'ar'), '8:02 م');
  });

  test('dayMonth renders short localized dates', () {
    final at = DateTime(2025, 11, 28);
    expect(AppDateFormat.dayMonth(at, 'en'), '28 Nov');
  });

  test('dayMonth keeps Western digits in Arabic (Ali, 4 Dec)', () {
    // intl answers Arabic with Arabic-Indic digits, and the ٥ of "٥ ديسمبر"
    // reads as a ٠ at phone size: the month looked like the tenth.
    final at = DateTime(2025, 12, 5);
    final text = AppDateFormat.dayMonth(at, 'ar');
    expect(text, contains('5'));
    expect(text, contains('ديسمبر'));
    for (final digit in '٠١٢٣٤٥٦٧٨٩'.split('')) {
      expect(text, isNot(contains(digit)));
    }
  });

  test('the formatter never converts: a UTC value prints its own clock', () {
    // Order times arrive on the device clock via AppInstant.parse, and
    // next_open_local is a Cairo wall clock with no offset. Adding toLocal()
    // here would move a vendor's opening time, so the formatter stays dumb.
    final utc = DateTime.utc(2026, 12, 5, 5, 24);
    expect(
      AppDateFormat.time(utc, 'en'),
      AppDateFormat.time(DateTime(2026, 12, 5, 5, 24), 'en'),
    );
  });
}
