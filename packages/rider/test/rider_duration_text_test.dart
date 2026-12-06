import 'package:flutter_test/flutter_test.dart';
import 'package:rider/l10n/rider_localizations_ar.dart';
import 'package:rider/l10n/rider_localizations_en.dart';
import 'package:rider/src/presentation/ready_ago.dart';

void main() {
  final ar = RiderLocalizationsAr();
  final en = RiderLocalizationsEn();

  test('Arabic minutes: the exact words at 1, 2, 3, 10, 11, 12', () {
    expect(
      [for (final n in [1, 2, 3, 10, 11, 12]) ar.riderDurationMinutes(n)],
      ['دقيقة', 'دقيقتين', '3 دقايق', '10 دقايق', '11 دقيقة', '12 دقيقة'],
    );
  });

  test('Arabic minutes: 0, 100, 103 and 111 follow the CLDR categories', () {
    // 0 is zero, 100 is other (n % 100 == 0), 103 is few (n % 100 in 3..10),
    // 111 is many (n % 100 in 11..99). The message defines few and other
    // only, so zero and many fall back to other.
    expect(
      [for (final n in [0, 100, 103, 111]) ar.riderDurationMinutes(n)],
      ['0 دقيقة', '100 دقيقة', '103 دقايق', '111 دقيقة'],
    );
  });

  test('Arabic hours: 0, 100, 103 and 111 follow the CLDR categories', () {
    expect(
      [for (final n in [0, 100, 103, 111]) ar.riderDurationHours(n)],
      ['0 ساعة', '100 ساعة', '103 ساعات', '111 ساعة'],
    );
  });

  test('Arabic hours: the exact words at 1, 2, 3, 10, 11, 12', () {
    expect(
      [for (final n in [1, 2, 3, 10, 11, 12]) ar.riderDurationHours(n)],
      ['ساعة', 'ساعتين', '3 ساعات', '10 ساعات', '11 ساعة', '12 ساعة'],
    );
  });

  test('English minutes and hours: one is singular, the rest plural', () {
    expect(en.riderDurationMinutes(1), '1 minute');
    expect(en.riderDurationMinutes(2), '2 minutes');
    expect(en.riderDurationHours(1), '1 hour');
    expect(en.riderDurationHours(2), '2 hours');
  });

  test('ready-ago sentences, Arabic', () {
    final now = DateTime.utc(2026, 1, 1, 12);
    String? at(int minutesAgo) =>
        readyAgo(ar, now.subtract(Duration(minutes: minutesAgo)), now);
    expect(at(0), ar.riderReadyJustNow);
    expect(at(1), 'جاهز بقاله دقيقة');
    expect(at(2), 'جاهز بقاله دقيقتين');
    expect(at(12), 'جاهز بقاله 12 دقيقة');
    expect(at(60), 'جاهز بقاله ساعة');
    expect(at(90), 'جاهز بقاله ساعة و30 دقيقة');
    expect(at(150), 'جاهز بقاله ساعتين و30 دقيقة');
    expect(at(121), 'جاهز بقاله ساعتين ودقيقة');
  });

  test('ready-ago sentences, English', () {
    final now = DateTime.utc(2026, 1, 1, 12);
    String? at(int minutesAgo) =>
        readyAgo(en, now.subtract(Duration(minutes: minutesAgo)), now);
    expect(at(1), 'Ready 1 minute ago');
    expect(at(12), 'Ready 12 minutes ago');
    expect(at(60), 'Ready 1 hour ago');
    expect(at(90), 'Ready 1 hour and 30 minutes ago');
  });

  test('no ready time gives no sentence', () {
    expect(readyAgo(ar, null, DateTime.utc(2026)), isNull);
  });
}
