import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rider's call and WhatsApp rows, and the customer's support rows behind
/// the same launcher, only render when `canLaunchUrl` answers true
/// (`riderDialer` in lib/features/rider/rider_wiring.dart and the probe in
/// lib/features/rider/rider_account_wiring.dart). iOS answers false for every
/// scheme that is not listed in `LSApplicationQueriesSchemes`
/// (UIApplication.canOpenURL), so without the list the buttons are hidden
/// instead of drawn, and a hidden button renders as nothing: a golden cannot
/// catch it. This asserts the declaration itself, the way
/// android_call_query_test.dart does for the manifest.
void main() {
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  /// The schemes declared in the LSApplicationQueriesSchemes array.
  List<String> declared() {
    final block = RegExp(
      r'<key>LSApplicationQueriesSchemes</key>\s*<array>([\s\S]*?)</array>',
    ).firstMatch(plist);
    if (block == null) return const [];
    return RegExp(
      r'<string>([^<]+)</string>',
    ).allMatches(block.group(1)!).map((m) => m.group(1)!).toList();
  }

  test('the plist declares every scheme the app probes', () {
    // tel: for the dialler, https for the https://wa.me support link
    expect(
      declared(),
      containsAll(<String>['tel', 'https']),
      reason: 'an undeclared scheme answers false on iOS and the rider and '
          'customer support rows hide',
    );
  });

  test('and declares nothing the app never probes', () {
    expect(
      declared().toSet(),
      <String>{'tel', 'https'},
      reason: 'a scheme listed here widens what the app can probe for with no '
          'call site behind it; add the probe and the entry together',
    );
  });
}
