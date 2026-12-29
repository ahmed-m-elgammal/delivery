import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The words this package uses for the shops a customer orders from.
///
/// The app says **shop** in English and **المحل** in Arabic. The code, the
/// database and the admin console say vendor, and that is fine: a customer
/// never reads any of them. What a customer reads comes out of these two files,
/// so this is where the word is held to (Ali, 29 Dec 2026, after the map's
/// "5 shops are not on the map yet": the customer's screen talks to the
/// customer, in their words).
///
/// The Arabic file is also being rewritten by a separate pass, so this test
/// only guards the shop word and says nothing about the rest of either file.
/// Every way the file could still name a shop's market instead of the shop.
/// One pattern, used by the guard and by the test that checks the guard, so a
/// form cannot be added to one and forgotten in the other.
final RegExp _market = RegExp(r'متجر|متاجر|أسواق|أسوق|سوق');

Map<String, String> _messages(String path) {
  final decoded = jsonDecode(File(path).readAsStringSync());
  final all = Map<String, dynamic>.from(decoded as Map);
  return {
    for (final entry in all.entries)
      // a key starting with @ is the string's own note to developers, not
      // something a customer reads
      if (!entry.key.startsWith('@')) entry.key: entry.value.toString(),
  };
}

void main() {
  final en = _messages('lib/l10n/catalog_en.arb');
  final ar = _messages('lib/l10n/catalog_ar.arb');

  test('no customer-facing line in English says vendor', () {
    final vendor = RegExp(r'vendors?', caseSensitive: false);
    final wrong = {
      for (final entry in en.entries)
        if (vendor.hasMatch(entry.value)) entry.key: entry.value,
    };
    expect(
      wrong,
      isEmpty,
      reason: 'these lines say vendor where the app says shop: $wrong',
    );
  });

  test('no customer-facing line in Arabic says متجر or سوق', () {
    final wrong = {
      for (final entry in ar.entries)
        if (_market.hasMatch(entry.value))
          entry.key: entry.value,
    };
    expect(
      wrong,
      isEmpty,
      reason: 'these lines say متجر where the app says المحل: $wrong',
    );
  });

  test('the guard catches every way the file could say market', () {
    // أسواق is أ س و ا ق, so سوق never matches inside it: the plural that slips
    // through a pattern of متجر|متاجر|أسوق|سوق (reviewer, #901). Every form
    // below has to be caught, so the guard is checked as well as the file.
    for (final wrong in ['متجر', 'متاجر', 'أسوق', 'أسواق', 'سوق', 'المتاجر']) {
      expect(_market.hasMatch(wrong), isTrue, reason: '$wrong slipped through');
    }
    for (final fine in ['محل', 'محلات', 'المحل']) {
      expect(_market.hasMatch(fine), isFalse, reason: '$fine is not the word');
    }
  });

  test('the two search hints name the shops in the same number', () {
    // the English is plural, so the Arabic has to be plural too: "shop" in one
    // and shops in the other is two different screens (reviewer, #901)
    expect(en['searchHint'], contains('shops'));
    expect(ar['searchHint'], contains('محلات'));
  });

  test('a shop is never a restaurant or a car in the Arabic', () {
    // the catalog lists markets and bakeries beside the restaurants, so the
    // general word for a shop is المحل, and the person who delivers is a طيار,
    // not a car (QA on #901: "ابحث عن طبق أو مطعم", "التوصيل بعربيات المطعم").
    for (final key in [
      'searchDishesHint',
      'vendorFleetVendor',
      'vendorCardOwnRiders',
    ]) {
      expect(ar[key], contains('محل'), reason: '$key does not name the shop');
      expect(
        ar[key],
        isNot(contains('مطعم')),
        reason: '$key calls a market a restaurant',
      );
      expect(
        ar[key],
        isNot(contains('عربيات')),
        reason: '$key gives the rider a car',
      );
    }
    for (final key in ['vendorFleetVendor', 'vendorFleetMarketak']) {
      expect(ar[key], contains('طيار'), reason: '$key does not say riders');
    }
  });

  test('the card and the shop page call the delivery the same thing', () {
    // English "Own riders" named nothing while the Arabic named the shop
    expect(en['vendorCardOwnRiders'], 'Shop delivery');
    expect(ar['vendorCardOwnRiders'], 'توصيل المحل');
  });

  test('the two languages carry the same strings', () {
    expect(
      en.keys.toSet().difference(ar.keys.toSet()),
      isEmpty,
      reason: 'a string with no Arabic is a line one language cannot read',
    );
    expect(ar.keys.toSet().difference(en.keys.toSet()), isEmpty);
  });
}
