import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/checkout/service_area.dart';
import 'package:mobile/l10n/app_localizations.dart';

/// The checkout line is the area the dashboard holds, in the customer's
/// language, and nothing at all when the dashboard holds nothing.
///
/// What this fences: the line used to fall back to a city name written into the
/// app, so a build that could not read the setting still told the customer
/// where they were. The last case here is that bug.
void main() {
  const area = ServiceArea(
    city: {'en': 'Arish', 'ar': 'العريش'},
    governorate: {'en': 'North Sinai', 'ar': 'شمال سيناء'},
  );
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  test('both names, joined the way each language joins them', () {
    expect(serviceAreaLine(area, 'en', en), 'Arish, North Sinai');
    expect(serviceAreaLine(area, 'ar', ar), 'العريش، شمال سيناء');
  });

  test('one name alone is shown alone', () {
    const cityOnly = ServiceArea(city: {'en': 'Arish'}, governorate: {});
    expect(serviceAreaLine(cityOnly, 'en', en), 'Arish');
    const governorateOnly = ServiceArea(
      city: {},
      governorate: {'en': 'North Sinai'},
    );
    expect(serviceAreaLine(governorateOnly, 'en', en), 'North Sinai');
  });

  test('nothing held is no line, never a place the app made up', () {
    expect(serviceAreaLine(null, 'en', en), isNull);
    expect(
      serviceAreaLine(const ServiceArea(city: {}, governorate: {}), 'ar', ar),
      isNull,
    );
  });

  test('a language the dashboard does not carry gets no line', () {
    expect(serviceAreaLine(area, 'fr', en), isNull);
  });
}
