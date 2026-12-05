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
