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
}
