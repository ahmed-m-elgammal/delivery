// The Arabic the customer reads has to sound like a shop in Arish talking to
// someone, not like a form. This test holds the voice still: it reads the
// Arabic ARB of every customer-facing module and fails on the markers that
// make a screen read as a manual, on Arabic-Indic digits where the app shows
// Western ones, and on one thing being named two ways on two screens.
//
// It is deliberately about copy, not behaviour: nothing here reads a widget.
// A red line names the module, the key and the Arabic, so the fix is obvious.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Customer-facing modules and where each one keeps its Arabic.
const _modules = <String, String>{
  'app': 'lib/l10n/app_ar.arb',
  'auth': '../packages/auth/lib/l10n/auth_ar.arb',
  'catalog': '../packages/catalog/lib/l10n/catalog_ar.arb',
  'cart': '../packages/cart/lib/l10n/cart_ar.arb',
  'location': '../packages/location/lib/l10n/location_ar.arb',
  'notifications': '../packages/notifications/lib/l10n/notifications_ar.arb',
  'orders': '../packages/orders/lib/l10n/orders_ar.arb',
  'profile': '../packages/profile/lib/l10n/profile_ar.arb',
  'settings': '../packages/settings/lib/l10n/settings_ar.arb',
};

/// Words and shapes that turn a shop into a government office. Each one is a
/// habit to break, not a style preference: a screen that says it reads as a
/// document, and the customer hears a stranger.
const _manualMarkers = <String, String>{
  'لم': 'the past tense of a report ("لم تعد متاحة"); a customer says مبقتش',
  'ليس': 'formal negation; Egyptian says مش or مفيش',
  'لا يوجد': 'formal negation; Egyptian says مفيش',
  'يوجد': 'formal "there exists"',
  'تعذر': 'a clerk refusing; the app says معرفناش',
  'تعذّر': 'a clerk refusing; the app says معرفناش',
  'سيتم': 'passive future of a circular ("سيتم حذف"); we do the thing and say it',
  'تم': 'passive past of a report ("تم تحديد موقعك"); say who did it',
  'إذا': 'formal conditional; Egyptian says لو or ولا',
  'قيد التحضير': 'bureaucratic state; the screen already says بيتحضّر',
  'بخصوص': 'letter-opening formality; a heading just names the thing',
  'للإلغاء': 'formal prepositional; a customer is told عشان تلغي',
  'الإتاحة': 'stock-room word; the customer hears متاح',
  'حاول': 'MSA imperative; the app says جرّب',
  'أضف': 'MSA imperative; the app says ضيف',
  'اختر': 'MSA imperative; the app says اختار',
  'اعرض': 'MSA imperative; the app says شوف',
  'إفراغ': 'a form noun; the app says فضّي',
  'اضغط': 'MSA imperative; the app says دوس',
  'تتبّع': 'MSA verb; the app says تابع',
  'المتابعة': 'MSA noun on a button; the app says كمّل',
  'متابعة': 'MSA noun on a button; the app says كمّل',
  'تابع عبر': 'MSA verb phrase on a button; the app says كمّل بـ',
  'أحدث': 'means newest, not later',
  'الافتراضي': 'loan translation of "default"; the badge says الأساسي',
  'غير متاح': 'formal negation; the app says مفيش',
  'غير صالح': 'formal negation; the app says مش هينفع',
  'أوردر': 'English "order" in a Cairo coffee-shop accent; the app says طلب',
  'المندوب': 'the app calls a rider الطيار on every other screen',
  'مندوب': 'the app calls a rider الطيار on every other screen',
  'سواق': 'the app calls a rider الطيار on every other screen',
  'متجر': 'the app calls a shop محل on the cart screen',
  'متاجر': 'the app calls a shop محل on the cart screen',
  'المتجر': 'the app calls a shop محل on the cart screen',
  'أسوق': 'the app calls a shop محل on the cart screen',
};

/// Keys whose Arabic must call an order line صنف, the word a shop uses, and
/// never منتج. Products on a pharmacy shelf are a different thing and keep
/// their own word.
const _itemCountKeys = <String>[
  'cartBarLabel',
  'itemsLabel',
  'itemCountLabel',
  'itemsAndTotal',
  'orderSummaryWithCount',
  'cashItemsLabel',
];

/// Copy that is allowed to stay formal because it is a legal or money term, or
/// because the word is the one the app deliberately keeps. Keyed by
/// "module/key" with the reason, so an exception is a decision on the record.
const _allowedFormal = <String, String>{
  'auth/termsPrefix': 'terms of service consent, a legal sentence',
  'auth/termsOfService': 'a legal document name',
  'auth/privacyPolicy': 'a legal document name',
  'settings/termsLabel': 'a legal document name',
  'settings/privacyLabel': 'a legal document name',
  'cart/cashOnDelivery': 'a payment term the customer must recognise',
  'orders/paymentCashOnDelivery': 'a payment term the customer must recognise',
  'catalog/pharmacyNoticeBody': 'a health claim, kept plain but exact',
  'settings/deleteAccountLabel': 'names a destructive account action',
  'settings/deleteConfirmTitle': 'names a destructive account action',
};

Map<String, String> _copy(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail('missing Arabic copy: $path');
  }
  final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return <String, String>{
    for (final entry in raw.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value as String,
  };
}

/// The Arabic with the shadda-correct forms removed, so a check for جرب finds
/// the typo and not the word we want.
String _unaccented(String arabic) =>
    arabic.replaceAll('جرّب', '').replaceAll('طبّق', '').replaceAll('كمّل', '');

/// True when [marker] stands on its own: a single word has to be a whole word,
/// so اختر does not fire on اخترته and لم does not fire on استلم. A marker
/// written as two words is looked for as it stands.
bool _says(String text, String marker) {
  if (marker.contains(' ')) return text.contains(marker);
  return text.split(RegExp(r'[^\u0621-\u064A\u064B-\u0652]+')).contains(marker);
}

void main() {
  final copy = <String, Map<String, String>>{
    for (final entry in _modules.entries) entry.key: _copy(entry.value),
  };

  group('the Arabic reads like a shop, not a manual', () {
    test('no bureaucratic marker survives on any customer screen', () {
      final hits = <String>[];
      for (final module in copy.entries) {
        for (final line in module.value.entries) {
          final key = '${module.key}/${line.key}';
          if (_allowedFormal.containsKey(key)) continue;
          final text = _unaccented(line.value);
          for (final marker in _manualMarkers.entries) {
            if (_says(text, marker.key)) {
              hits.add('$key: "${marker.key}" (${marker.value}) in '
                  '"${line.value}"');
            }
          }
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('digits are Western in Arabic too', () {
      final arabicIndic = RegExp('[٠-٩]');
      final hits = <String>[
        for (final module in copy.entries)
          for (final line in module.value.entries)
            if (arabicIndic.hasMatch(line.value))
              '${module.key}/${line.key}: "${line.value}"',
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('no doubled space inside a line the customer reads', () {
      final hits = <String>[
        for (final module in copy.entries)
          for (final line in module.value.entries)
            if (line.value.contains('  '))
              '${module.key}/${line.key}: "${line.value}"',
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('"try again" is written one way', () {
      final hits = <String>[
        for (final module in copy.entries)
          for (final line in module.value.entries)
            if (_says(_unaccented(line.value), 'جرب'))
              '${module.key}/${line.key}: "${line.value}"',
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });

  group('one thing, one word', () {
    test('an order line is صنف everywhere it is counted', () {
      final hits = <String>[
        for (final module in copy.entries)
          for (final key in _itemCountKeys)
            if ((module.value[key] ?? '').contains('منتج'))
              '${module.key}/$key: "${module.value[key]}"',
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('the Arabic still says everything the English says', () {
      final missing = <String>[];
      for (final module in _modules.keys) {
        final en = _copy(_modules[module]!.replaceAll('_ar.arb', '_en.arb'));
        final ar = copy[module]!;
        for (final key in en.keys) {
          if (!ar.containsKey(key)) missing.add('$module/$key');
        }
      }
      expect(missing, isEmpty, reason: missing.join('\n'));
    });

    test('every placeholder in the English is in the Arabic', () {
      final placeholder = RegExp(r'\{([A-Za-z][A-Za-z0-9_]*)\s*[,}]');
      final hits = <String>[];
      for (final module in _modules.keys) {
        final en = _copy(_modules[module]!.replaceAll('_ar.arb', '_en.arb'));
        final ar = copy[module]!;
        for (final key in en.keys) {
          final enArgs = placeholder
              .allMatches(en[key]!)
              .map((m) => m.group(1))
              .toSet();
          final arArgs = placeholder
              .allMatches(ar[key] ?? '')
              .map((m) => m.group(1))
              .toSet();
          final lost = enArgs.difference(arArgs);
          if (lost.isNotEmpty) {
            hits.add('$module/$key drops ${lost.join(", ")}');
          }
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });
}
