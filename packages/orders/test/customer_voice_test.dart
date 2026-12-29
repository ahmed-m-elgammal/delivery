import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/customer_voice_copy.dart';

/// The orders screens, held to the same rule as the cart (Ali, 29 Dec 2026): a
/// customer reads what happened to their order and what to do next, never a
/// report on the app's own state.
///
/// Read from the ARB files themselves, so a new status or a new refusal is
/// covered the day it is added, and the rewritten sentences are pinned in
/// support/customer_voice_copy.dart, one map per language.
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
/// banned in a message is banned inside `{count, plural, ...}` too.
String _words(String value) {
  var text = value;
  text = text.replaceAll(RegExp(r'\{[A-Za-z_][A-Za-z0-9_]*\}'), ' ');
  text = text.replaceAll(
    RegExp(r'\{[A-Za-z_][A-Za-z0-9_]*\s*,\s*(plural|select|selectordinal)\s*,'),
    ' ',
  );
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
