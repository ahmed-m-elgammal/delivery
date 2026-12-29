import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/customer_voice_copy.dart';

/// A customer is never told about the platform's own problems (Ali, 29 Dec
/// 2026): no internal counts, no gap reports, no system state, no reason that is
/// really about the app rather than about their order.
///
/// The rule is checked against the ARB files themselves, so a key added next
/// month is covered the day it lands, and the sentences the pass rewrote are
/// pinned in support/customer_voice_copy.dart, one map per language, so the
/// Arabic pass edits the words in one place instead of inside this test.
void main() {
  final en = _arb('lib/l10n/cart_en.arb');
  final ar = _arb('lib/l10n/cart_ar.arb');

  group('the cart and the checkout talk about the order', () {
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
          if (en[key] == ar[key] &&
              RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(_words(en[key]!)))
            '$key: ${en[key]}',
      ];
      expect(copied, isEmpty, reason: 'untranslated:\n${copied.join('\n')}');
    });

    test('Arabic carries no Latin letters outside its placeholders', () {
      final hits = [
        for (final entry in ar.entries)
          if (RegExp('[A-Za-z]').hasMatch(_words(entry.value)))
            '${entry.key}: ${entry.value}',
      ];
      expect(hits, isEmpty, reason: 'Latin in the Arabic:\n${hits.join('\n')}');
    });
  });

  group('the sentences Ali read, in both languages', () {
    test('both languages pin the same keys', () {
      expect(copyAr.keys.toSet(), copyEn.keys.toSet());
    });
    for (final entry in copyEn.entries) {
      test(entry.key, () {
        expect(en[entry.key], entry.value, reason: '${entry.key} (en)');
        expect(ar[entry.key], copyAr[entry.key], reason: '${entry.key} (ar)');
      });
    }
  });
}

/// Phrases that only make sense to whoever built the app. English first.
const _enBanned = <String>[
  'map point',
  'not supported',
  'in the app yet',
  "couldn't be read",
  "couldn't tell",
  'idempotency',
  'vendor',
  'we are confirming',
  'price your order',
  'pricing your order',
  'the server',
  'system',
  'could not save',
  'no point to open',
  "map isn't available",
  'distance for this order',
];

/// The same, in the Arabic the app ships.
const _arBanned = <String>[
  'نظام',
  'السيرفر',
  'مش مدعوم',
  'مقدرناش نقرا',
  'مش عارفين إذا',
  'الخريطة مش متاحة',
  'مفيش نقطة نفتح',
  'نقطة على الخريطة',
  'أكتر من اللي الطلب الواحد بياخدهم',
  'مش بتنفع تتطلب من التطبيق',
  // the app calls them shops everywhere else; a second name for the same thing
  // on the same screen reads as a different thing
  'متجر',
];

Map<String, String> _arb(String path) {
  final raw = json.decode(File(path).readAsStringSync()) as Map<String, Object?>;
  return {
    for (final entry in raw.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value! as String,
  };
}

/// The words of a line, with the ICU scaffolding taken out: the plural header,
/// its arm selectors and the braces. The arms themselves stay, because a word
/// banned in a message is banned inside `{count, plural, ...}` too - the first
/// version of this guard stripped everything between braces and let
/// `{count, plural, one{vendor} other{vendors}}` through untouched.
String _words(String value) {
  var text = value;
  // a plain placeholder carries a value, not a word: {vendor}, {countText}
  text = text.replaceAll(RegExp(r'\{[A-Za-z_][A-Za-z0-9_]*\}'), ' ');
  // the plural/select header, up to its first arm
  text = text.replaceAll(
    RegExp(r'\{[A-Za-z_][A-Za-z0-9_]*\s*,\s*(plural|select|selectordinal)\s*,'),
    ' ',
  );
  // the arm selectors and their names; the words inside each arm stay
  text = text.replaceAll(RegExp(r'=\d+'), ' ');
  text = text.replaceAll(
    RegExp(r'(?<![A-Za-z])(zero|one|two|few|many|other)(?![A-Za-z])'),
    ' ',
  );
  return text.replaceAll(RegExp(r'[{}]'), ' ');
}

List<String> _hits(Map<String, String> copy, List<String> banned) => [
  for (final entry in copy.entries)
    for (final phrase in banned)
      if (_words(entry.value).toLowerCase().contains(phrase.toLowerCase()))
        '${entry.key}: "${entry.value}" ($phrase)',
];
