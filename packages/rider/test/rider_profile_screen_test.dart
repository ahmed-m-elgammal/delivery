import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_profile_screen.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_orders.dart';

void main() {
  setUpAll(loadBrandFonts);

  Widget profile(
    FakeAccount a, {
    RiderOrdersRepository? orders,
    List<String>? languages,
    void Function()? onSignOut,
    void Function(String)? onCall,
    void Function(Uri)? onOpenLink,
    String? version,
  }) => RiderProfileScreen(
    services: servicesFor(
      a,
      languages: languages,
      onCall: onCall,
      onOpenLink: onOpenLink,
      versionLabel: version,
    ),
    orders: orders ?? FakeOrders([payload([], hasActivePart: false)]),
    onSignOut: onSignOut ?? () {},
  );

  testWidgets('header: name, phone left to right in Arabic', (t) async {
    await pumpRider(t, profile(FakeAccount()), locale: const Locale('ar'));
    final phone = t.widget<Text>(find.text('+201000000009'));
    expect(phone.textDirection, TextDirection.ltr);
    expect(find.text('Mona Ali'), findsOneWidget);
  });

  testWidgets('no name: the phone is the main line, never a placeholder', (
    t,
  ) async {
    final a = FakeAccount(profile: const RiderProfile(phone: '+201000000009'));
    await pumpRider(t, profile(a));
    expect(find.text('+201000000009'), findsOneWidget);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.text('?'), findsNothing);
  });

  testWidgets('no name and no phone: nothing under the avatar', (t) async {
    final a = FakeAccount(profile: const RiderProfile());
    await pumpRider(t, profile(a));
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.textContaining('+20'), findsNothing);
  });

  testWidgets('the language control reads the running locale', (t) async {
    await pumpRider(t, profile(FakeAccount()), locale: const Locale('en'));
    final tick = find.descendant(
      of: find.ancestor(
        of: find.text('English'),
        matching: find.byType(InkWell),
      ),
      matching: find.byIcon(Icons.check_rounded),
    );
    expect(tick, findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('العربية'),
          matching: find.byType(InkWell),
        ),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsNothing,
    );
  });

  testWidgets('tapping a language hands its code to the app', (t) async {
    final languages = <String>[];
    await pumpRider(t, profile(FakeAccount(), languages: languages));
    await t.tap(find.text('العربية'));
    await t.pump();
    expect(languages, ['ar']);
  });

  testWidgets('support buttons hide when their number is not configured', (
    t,
  ) async {
    await pumpRider(t, profile(FakeAccount()));
    expect(find.text('Call support'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
  });

  testWidgets('WhatsApp shows when a number and a launcher exist', (t) async {
    final links = <Uri>[];
    final a = FakeAccount(support: const RiderSupport(whatsapp: '201000000001'));
    await pumpRider(t, profile(a, onOpenLink: links.add));
    await t.tap(find.text('WhatsApp'));
    expect(links.single.toString(), 'https://wa.me/201000000001');
  });

  testWidgets('call support hides with no dialler even if a number exists', (
    t,
  ) async {
    final a = FakeAccount(support: const RiderSupport(phone: '+20100'));
    await pumpRider(t, profile(a));
    expect(find.text('Call support'), findsNothing);
  });

  testWidgets('version line hides when no version is wired', (t) async {
    await pumpRider(t, profile(FakeAccount()));
    expect(find.textContaining('Version'), findsNothing);
    await pumpRider(t, profile(FakeAccount(), version: '1.4.0'));
    expect(find.text('Version 1.4.0'), findsOneWidget);
  });

  testWidgets('load error with no data shows a button, not a link', (t) async {
    await pumpRider(t, profile(FakeAccount(loadFails: true)));
    expect(find.text("We couldn't load your account. Try again"), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Try again'), findsOneWidget);
  });

  testWidgets('log out is blocked while an order is unfinished', (t) async {
    var signedOut = false;
    await pumpRider(
      t,
      profile(
        FakeAccount(),
        orders: FakeOrders([payload([card()], hasActivePart: true)]),
        onSignOut: () => signedOut = true,
      ),
    );
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    expect(find.text('You have an order in progress. Finish it first.'),
        findsOneWidget);
    expect(find.text('Stay'), findsNothing);
    expect(signedOut, isFalse);
  });

  testWidgets('log out explains an order the list cannot show', (t) async {
    await pumpRider(
      t,
      profile(
        FakeAccount(),
        orders: FakeOrders([payload([], hasActivePart: true)]),
      ),
    );
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    expect(find.text("One of your orders isn't in the list."), findsOneWidget);
  });

  testWidgets('log out dialog: Stay and a tap outside change nothing', (
    t,
  ) async {
    var signedOut = false;
    await pumpRider(t, profile(FakeAccount(), onSignOut: () => signedOut = true));
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    await t.tap(find.text('Stay'));
    await t.pumpAndSettle();
    expect(signedOut, isFalse);
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(2, 2));
    await t.pumpAndSettle();
    expect(signedOut, isFalse);
  });

  testWidgets('log out dialog: the outlined button signs out', (t) async {
    var signedOut = false;
    await pumpRider(t, profile(FakeAccount(), onSignOut: () => signedOut = true));
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await t.pumpAndSettle();
    expect(signedOut, isTrue);
  });

  testWidgets('deletion: the server code decides the sentence, cash first', (
    t,
  ) async {
    final a = FakeAccount()
      ..nextWrite = const RiderRefusal(RiderRefusalCode.cashUnsettled);
    await pumpRider(
      t,
      profile(
        a,
        orders: FakeOrders([payload([card()], hasActivePart: true)]),
      ),
    );
    await t.tap(find.text('Request account deletion'));
    await t.pumpAndSettle();
    await t.tap(find.text('Send request'));
    await t.pumpAndSettle();
    expect(find.text('You have cash from deliveries. Hand it in first.'),
        findsOneWidget);
    expect(find.textContaining('unfinished order'), findsNothing);
  });

  testWidgets('deletion: sent state has no cancel link and no second send', (
    t,
  ) async {
    final a = FakeAccount();
    await pumpRider(t, profile(a));
    await t.tap(find.text('Request account deletion'));
    await t.pumpAndSettle();
    await t.tap(find.text('Send request'));
    await t.pumpAndSettle();
    // the phone is wrapped in a left-to-right isolate (U+2066 ... U+2069), so
    // it keeps its order inside an Arabic sentence; the English line carries
    // the same invisible marks
    expect(
      find.text("Request sent. We'll call you on \u2066+201000000009\u2069."),
      findsOneWidget,
    );
    expect(find.textContaining('Cancel'), findsNothing);
    expect(find.text('Send request'), findsNothing);
    expect(a.deletionRequests, 1);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.text('Deletion request sent'), findsOneWidget);
    expect(find.text('Request account deletion'), findsNothing);
  });

  testWidgets('every tappable row is at least 56 high', (t) async {
    await pumpRider(
      t,
      profile(
        FakeAccount(support: const RiderSupport(whatsapp: '2010')),
        onOpenLink: (_) {},
      ),
      scale: 1.3,
    );
    for (final label in ['English', 'العربية', 'WhatsApp']) {
      final box = t.getSize(
        find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first,
      );
      expect(box.height, greaterThanOrEqualTo(56), reason: label);
    }
  });
}
