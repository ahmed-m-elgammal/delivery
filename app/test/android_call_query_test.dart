import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rider's call buttons only render when `canLaunchUrl('tel:')` answers
/// true (`_dialer` in `lib/main.dart`). Android 11 and later hide every package
/// the manifest does not declare, so that answer is false unless the dialler is
/// listed in `<queries>`, and the buttons disappear on the platform the riders
/// actually use. A hidden button renders as nothing, so a golden cannot catch
/// it; this asserts the declaration itself.
void main() {
  final manifest =
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  test('the manifest declares the dialler inside <queries>', () {
    final queries = RegExp(r'<queries>[\s\S]*?</queries>').stringMatch(manifest);
    expect(queries, isNotNull, reason: 'the manifest has no <queries> block');
    expect(
      RegExp(r'<action android:name="android\.intent\.action\.DIAL"\s*/>')
          .hasMatch(queries!),
      isTrue,
      reason: 'without the DIAL query, canLaunchUrl(tel:) is false on '
          'Android 11+ and both rider call buttons hide',
    );
    expect(
      RegExp(r'<data android:scheme="tel"\s*/>').hasMatch(queries),
      isTrue,
      reason: 'the DIAL query has to name the tel scheme the probe asks for',
    );
  });

  test('and declares it once, so the app does not claim to be a dialler', () {
    expect(
      RegExp(r'android\.intent\.action\.DIAL').allMatches(manifest).length,
      1,
      reason: 'one DIAL action, inside <queries>; a second one as a top-level '
          'intent filter would register the app as something that handles '
          'phone numbers',
    );
  });
}
