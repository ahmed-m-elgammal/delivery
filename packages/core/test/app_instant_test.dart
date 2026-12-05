import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(initializeDateFormatting);

  // Order af107049 was placed at 07:24 in Cairo (UTC+2) on 5 Dec 2026, so
  // the backend holds 05:24 UTC for it.
  final placedMoment = DateTime.utc(2026, 12, 5, 5, 24);

  test('a Z instant keeps the moment and takes the device clock', () {
    final at = AppInstant.parse('2026-12-05T05:24:00Z');
    expect(at, isNotNull);
    expect(at!.isUtc, isFalse);
    expect(at.toUtc(), placedMoment);
    expect(at, placedMoment.toLocal());
  });

  test('an offset instant reads as the same moment', () {
    expect(
      AppInstant.parse('2026-12-05T05:24:00+00:00'),
      placedMoment.toLocal(),
    );
    expect(
      AppInstant.parse('2026-12-05T07:24:00+02:00'),
      placedMoment.toLocal(),
    );
  });

  test('the wire form the API sends reads as the same moment', () {
    // Verbatim from the test project (fvfmxmvfnzqfpfbztpuw): the placed_at
    // of order af107049, read over PostgREST. Offset form with microseconds,
    // no Z, which is why the offset case is not decoration.
    final at = AppInstant.parse('2026-12-05T05:24:00.749297+00:00')!;
    expect(at, DateTime.utc(2026, 12, 5, 5, 24, 0, 749, 297).toLocal());
    expect(at.isUtc, isFalse);
    expect(
      AppDateFormat.time(at, 'en'),
      AppDateFormat.time(DateTime.utc(2026, 12, 5, 5, 24).toLocal(), 'en'),
    );
  });

  test('the printed clock follows the device, never a fixed zone', () {
    final at = AppInstant.parse('2026-12-05T05:24:00Z')!;
    // On a Cairo device this is "7:24 AM"; on a UTC device, "5:24 AM".
    // Both runs print the wall clock of the same moment on that device.
    expect(
      AppDateFormat.time(at, 'en'),
      AppDateFormat.time(placedMoment.toLocal(), 'en'),
    );
    expect(at.timeZoneOffset, placedMoment.toLocal().timeZoneOffset);
  });

  test('a Cairo wall-clock value is left as the backend sent it', () {
    // catalog_vendor_cards() sends next_open_local as wall-clock time with
    // no offset; converting it would move a vendor's opening time.
    final at = AppInstant.parse('2026-12-05T09:00:00');
    expect(at!.hour, 9);
    expect(at.minute, 0);
  });

  test('missing and unreadable values are null', () {
    expect(AppInstant.parse(null), isNull);
    expect(AppInstant.parse(''), isNull);
    expect(AppInstant.parse(17), isNull);
    expect(AppInstant.parse('not a time'), isNull);
  });
}
