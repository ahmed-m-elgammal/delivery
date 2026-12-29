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

  group('the guard reads what a customer would read', () {
    test('a plural whose arms are single words is read, not skipped', () {
      // the shape that slipped through the first guard: the arms are the words
      expect(
        _words('{count, plural, =1{vendor} other{vendors}}'),
        allOf(contains('vendor'), contains('vendors')),
      );
      expect(
        _words('{max, plural, =1{متجر واحد} other{{max} متاجر}}'),
        contains('متاجر'),
      );
    });

    test('a placeholder is a value, not a word', () {
      expect(_words('About your {vendor} bag'), isNot(contains('vendor')));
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
  // every name the app might use for a shop, singular and plural, with the
  // hamza spellings: one list, so a guard cannot miss the form a translator
  // happened to pick
  'متجر',
  'متاجر',
  'سوق',
  'أسوق',
  'أسواق',
];

Map<String, String> _arb(String path) {
  final raw = json.decode(File(path).readAsStringSync()) as Map<String, Object?>;
  return {
    for (final entry in raw.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value! as String,
  };
}

/// The words of a line, with the ICU scaffolding taken out. A plural's arms are
/// read, not dropped: `{count, plural, =1{vendor} other{vendors}}` says vendor
/// twice and the first version of this guard let it through, because it deleted
/// everything between braces before it looked. A plain placeholder ({vendor},
/// {countText}) carries a value, not a word, so it goes.
String _words(String value) {
  final out = StringBuffer();
  var i = 0;
  while (i < value.length) {
    if (value[i] != '{') {
      out.write(value[i]);
      i++;
      continue;
    }
    final end = _closingBrace(value, i);
    if (end < 0) {
      i++;
      continue;
    }
    final parts = value.substring(i + 1, end).split(',');
    final isPlural = parts.length >= 3 &&
        RegExp(r'^\s*(plural|select|selectordinal)\s*$').hasMatch(parts[1]);
    if (isPlural) {
      out
        ..write(' ')
        ..write(_arms(parts.skip(2).join(',')))
        ..write(' ');
    }
    i = end + 1;
  }
  return out.toString();
}

/// The words inside each arm of a plural, with the arm labels dropped.
String _arms(String rest) {
  final out = StringBuffer();
  var i = 0;
  while (i < rest.length) {
    final open = rest.indexOf('{', i);
    if (open < 0) break;
    final close = _closingBrace(rest, open);
    if (close < 0) break;
    out
      ..write(' ')
      ..write(_words(rest.substring(open + 1, close)));
    i = close + 1;
  }
  return out.toString();
}

/// The index of the brace that closes the one at [open], or -1.
int _closingBrace(String text, int open) {
  var depth = 0;
  for (var i = open; i < text.length; i++) {
    if (text[i] == '{') depth++;
    if (text[i] == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

List<String> _hits(Map<String, String> copy, List<String> banned) => [
  for (final entry in copy.entries)
    for (final phrase in banned)
      if (_words(entry.value).toLowerCase().contains(phrase.toLowerCase()))
        '${entry.key}: "${entry.value}" ($phrase)',
];
