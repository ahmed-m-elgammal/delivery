import 'dart:io';

import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the redirect url, Android manifest and iOS plist agree', () {
    final uri = Uri.parse(AuthConfig.redirectUrl);
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      manifest,
      contains('android:scheme="${uri.scheme}" android:host="${uri.host}"'),
    );
    expect(plist, contains('<string>${uri.scheme}</string>'));
  });
}
