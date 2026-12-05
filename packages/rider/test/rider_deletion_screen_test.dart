import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/src/presentation/rider_deletion_screen.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';

/// The deletion request screen. Its sent line is the one place a phone number
/// sits inside a sentence, so it is the one place the isolate marks matter: in
/// Arabic a bare number next to a plus sign otherwise reads out of order.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> open(
    WidgetTester t,
    FakeAccount a, {
    String? phone,
    Locale locale = const Locale('ar'),
  }) => pumpRider(
    t,
    RiderDeletionScreen(account: a, canCallSupport: false, phone: phone),
    locale: locale,
  );

  testWidgets('the sent line isolates the phone so it reads in order', (
    t,
  ) async {
    final a = FakeAccount();
    await open(t, a, phone: '+201000000009');
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(find.textContaining('\u2066+201000000009\u2069'), findsOneWidget);
    expect(a.deletionRequests, 1);
  });

  testWidgets('with no phone the sent line carries no number and no marks', (
    t,
  ) async {
    final a = FakeAccount();
    await open(t, a);
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(find.textContaining('\u2066'), findsNothing);
    expect(a.deletionRequests, 1);
  });
}
