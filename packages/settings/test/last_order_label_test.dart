import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:settings/settings.dart';
import 'package:settings/src/presentation/last_order_label.dart';

/// The Order history subtitle (Ali 123035249): "Last order: 3 days ago", with
/// the Arabic dual and plural forms, and Western digits in both languages.
void main() {
  Future<SettingsLocalizations> load(String code) =>
      SettingsLocalizations.delegate.load(Locale(code));

  final now = DateTime(2026, 12, 13, 21, 30);

  test('English counts days from the calendar, not from 24-hour spans', () async {
    final en = await load('en');
    expect(lastOrderLabel(en, now, now: now), 'Last order: today');
    expect(
      lastOrderLabel(en, DateTime(2026, 12, 12, 23, 0), now: now),
      'Last order: yesterday',
    );
    expect(
      lastOrderLabel(en, DateTime(2026, 12, 10), now: now),
      'Last order: 3 days ago',
    );
    expect(
      lastOrderLabel(en, DateTime(2026, 12, 1), now: now),
      'Last order: 12 days ago',
    );
  });

  test('Arabic uses its dual and its two plural forms', () async {
    final ar = await load('ar');
    expect(lastOrderLabel(ar, now, now: now), 'آخر طلب: النهارده');
    expect(
      lastOrderLabel(ar, DateTime(2026, 12, 12, 9), now: now),
      'آخر طلب: امبارح',
    );
    expect(
      lastOrderLabel(ar, DateTime(2026, 12, 11), now: now),
      'آخر طلب: من يومين',
    );
    expect(
      lastOrderLabel(ar, DateTime(2026, 12, 10), now: now),
      'آخر طلب: من 3 أيام',
    );
    expect(
      lastOrderLabel(ar, DateTime(2026, 12, 1), now: now),
      'آخر طلب: من 12 يوم',
    );
  });

  test('a date in the future reads as today, never as a negative count', () async {
    final en = await load('en');
    expect(
      lastOrderLabel(en, DateTime(2026, 12, 20), now: now),
      'Last order: today',
    );
  });
}
