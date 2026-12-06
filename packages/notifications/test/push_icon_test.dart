import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The push's small icon and the languages its string names resolve from are
/// Android resources, which no Dart code can compile-check. These tests read
/// the same files the Android build does.
void main() {
  final manifest = File('../../app/android/app/src/main/AndroidManifest.xml');
  const res = '../../app/android/app/src/main/res';

  test('the manifest names a small icon for every push', () {
    final xml = manifest.readAsStringSync();
    expect(
      xml,
      contains('com.google.firebase.messaging.default_notification_icon'),
    );
    expect(xml, contains('@drawable/ic_stat_marketak'));
  });

  test('the small icon is one white silhouette', () {
    final icon = File('$res/drawable/ic_stat_marketak.xml');
    expect(icon.existsSync(), isTrue);
    final xml = icon.readAsStringSync();
    expect(xml, contains('<vector'));
    // the system tints a notification small icon, so it carries no colour of
    // its own: white shapes on nothing
    final colours = RegExp(r'#[0-9A-Fa-f]{6,8}')
        .allMatches(xml)
        .map((m) => m[0]!.toUpperCase())
        .toSet();
    expect(colours, {'#FFFFFFFF', '#00000000'});
  });

  test('the app declares the two languages a push can arrive in', () {
    expect(
      manifest.readAsStringSync(),
      contains('android:localeConfig="@xml/locale_config"'),
    );
    final config = File('$res/xml/locale_config.xml').readAsStringSync();
    expect(config, contains('android:name="en"'));
    expect(config, contains('android:name="ar"'));
  });
}
