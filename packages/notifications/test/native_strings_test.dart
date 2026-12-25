import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The server sends string names and the phone resolves them from its own
/// resources, so those resources must say what the app's ARB says.
Map<String, String> _arb(String lang) {
  final json = jsonDecode(
    File('lib/l10n/notifications_$lang.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  return {
    for (final e in json.entries)
      if (e.key.startsWith(RegExp('pushTitle|pushBody|pushStatus')))
        e.key.replaceAllMapped(
          RegExp('[A-Z]'),
          (m) => '_${m[0]!.toLowerCase()}',
        ): e.value as String,
  };
}

Map<String, String> _android(String dir) {
  final xml = File('../../app/android/app/src/main/res/$dir/push_strings.xml')
      .readAsStringSync();
  return {
    for (final m in RegExp(
      r'<string name="([a-z_]+)">([^<]*)</string>',
    ).allMatches(xml))
      m[1]!: m[2]!,
  };
}

Map<String, String> _ios(String lang) {
  final text = File('../../app/ios/Runner/$lang.lproj/Localizable.strings')
      .readAsStringSync();
  return {
    for (final m in RegExp(
      r'^"([a-z_]+)" = "([^"]*)";$',
      multiLine: true,
    ).allMatches(text))
      m[1]!: m[2]!,
  };
}

void main() {
  for (final (lang, dir) in [('en', 'values'), ('ar', 'values-ar')]) {
    test('Android push strings match the app strings ($lang)', () {
      expect(_android(dir), _arb(lang));
    });
    test('iOS push strings match the app strings ($lang)', () {
      expect(_ios(lang), _arb(lang));
    });
  }

  test('a push body says the event, never the title again', () {
    for (final lang in ['en', 'ar']) {
      final strings = _arb(lang);
      final title = strings['push_title_order']!.toLowerCase();
      for (final entry in strings.entries) {
        if (!entry.key.startsWith('push_status_')) continue;
        expect(
          entry.value.toLowerCase().contains(title),
          isFalse,
          reason: '${entry.key} ($lang) repeats the title "$title"',
        );
      }
    }
  });

  test('every status the server can name has a line', () {
    final names = _arb('en').keys;
    for (final code in [
      'placed',
      'accepted',
      'preparing',
      'ready',
      'picked_up',
      'on_the_way',
      'delivered',
      'cancelled',
      'rejected',
      'ready_for_pickup',
      'collected',
      'part_delivered',
      'updated',
    ]) {
      expect(names, contains('push_status_$code'));
    }
    expect(names, contains('push_title_order'));
  });
}
