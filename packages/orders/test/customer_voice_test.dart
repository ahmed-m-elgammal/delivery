import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The orders screens, held to the same rule as the cart (Ali, 29 Dec 2026): a
/// customer reads what happened to their order and what to do next, never a
/// report on the app's own state.
///
/// Read from the ARB files themselves, so a new status or a new refusal is
/// covered the day it is added, and pinned on the lines that were rewritten.
void main() {
  final en = _arb('lib/l10n/orders_en.arb');
  final ar = _arb('lib/l10n/orders_ar.arb');

  group('the orders screens talk about the order', () {
    test('English names no internals', () {
      final hits = _hits(en, _enBanned);
      expect(
        hits,
        isEmpty,
        reason: 'These lines explain the app instead of the order:\n'
            '${hits.join('\n')}',
      );
    });

    test('Arabic names no internals', () {
      final hits = _hits(ar, _arBanned);
      expect(
        hits,
        isEmpty,
        reason: 'These lines explain the app instead of the order:\n'
            '${hits.join('\n')}',
      );
    });

    test('every English line has an Arabic one, and neither is the other', () {
      expect(ar.keys.toSet(), en.keys.toSet(), reason: 'keys differ');
      // a line made only of placeholders and separators ("{amount} {currency}")
      // reads the same in both languages and has no words to translate
      final copied = [
        for (final key in en.keys)
          if (en[key] == ar[key] && RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(_bare(en[key]!)))
            '$key: ${en[key]}',
      ];
      expect(copied, isEmpty, reason: 'untranslated:\n${copied.join('\n')}');
    });

    test('Arabic carries no Latin letters outside its placeholders', () {
      final hits = [
        for (final entry in ar.entries)
          if (RegExp('[A-Za-z]').hasMatch(_bare(entry.value)))
            '${entry.key}: ${entry.value}',
      ];
      expect(hits, isEmpty, reason: 'Latin in the Arabic:\n${hits.join('\n')}');
    });
  });

  group('the sentences Ali read, in both languages', () {
    for (final entry in _copy.entries) {
      test(entry.key, () {
        expect(en[entry.key], entry.value.$1, reason: '${entry.key} (en)');
        expect(ar[entry.key], entry.value.$2, reason: '${entry.key} (ar)');
      });
    }
  });
}

const _enBanned = <String>[
  'vendor',
  "we don't have",
  "couldn't load",
  "couldn't cancel",
  'the server',
  'system',
];

const _arBanned = <String>[
  'مبقاش عندنا',
  'حصلت مشكلة في التحميل',
  'معرفناش نلغي',
  'السيرفر',
  'نظام',
];

const _copy = <String, (String, String)>{
  'loadError': (
    "Your orders aren't showing right now. Try again.",
    'طلباتك مش ظاهرة دلوقتي. جرّب تاني.',
  ),
  'orderAgainUnavailable': (
    "Those items aren't on the menu any more, so this order can't be repeated.",
    'الأصناف دي مبقاش موجودة في المنيو، فالطلب ده مش هينفع يتكرر.',
  ),
  'cancelFailed': (
    "That didn't go through, and your order is still on. Try again.",
    'الإلغاء ما تمش، وطلبك لسه شغال. جرّب تاني.',
  ),
  'stepRejected': (
    'Not accepted',
    'المحل رفضه',
  ),
  'vendorCountLabel': (
    '{count, plural, =1{{countText} shop} other{{countText} shops}}',
    '{count, plural, =1{محل واحد} =2{محلين} few{{countText} محلات} '
        'many{{countText} محلًا} other{{countText} محل}}',
  ),
  'activeOrderMeta': (
    '{vendors} · {items} · {payment}',
    '{vendors} · {items} · {payment}',
  ),
  'cancelConfirmBody': (
    'The whole order is cancelled, for every shop.',
    'الطلب كله هيتلغي، لكل المحلات.',
  ),
  'cashCheckBag': (
    "Check the bag before you pay. If something's missing or wrong, refuse it "
        "and don't pay for it.",
    'اتأكد من الشنطة قبل ما تدفع. حاجة ناقصة أو غلط؟ ارفضها ومتدفعش عنها.',
  ),
};

Map<String, String> _arb(String path) {
  final raw = json.decode(File(path).readAsStringSync()) as Map<String, Object?>;
  return {
    for (final entry in raw.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value! as String,
  };
}

/// A line without its placeholders, so a `{vendor}` placeholder is not read as
/// the word and a plural branch is not read as Latin in the Arabic.
String _bare(String value) {
  final out = StringBuffer();
  var depth = 0;
  for (final unit in value.codeUnits) {
    if (unit == 0x7B) {
      depth++;
    } else if (unit == 0x7D) {
      if (depth > 0) depth--;
    } else if (depth == 0) {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

List<String> _hits(Map<String, String> copy, List<String> banned) => [
  for (final entry in copy.entries)
    for (final phrase in banned)
      if (_bare(entry.value).toLowerCase().contains(phrase.toLowerCase()))
        '${entry.key}: "${entry.value}" ($phrase)',
];
