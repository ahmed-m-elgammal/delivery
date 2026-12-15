import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_orders.dart';

/// The door on the order card (0156): floor, flat, landmark and the customer's
/// note, drawn for a rider standing at the building, plus the two ways to reach
/// the person behind it.
///
/// The card used to draw the name, the phone and the street line, so a rider at
/// the gate had the building and nothing else. The four parts are the last few
/// metres of the job, which is why they are asserted here rather than left to
/// the frames.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> order(
    WidgetTester t, {
    required Locale locale,
    Map<String, dynamic>? json,
    void Function(String phone)? onCall,
    void Function(Uri link)? onOpenMaps,
    double height = 844,
  }) async {
    final card = json ?? _doorCard(locale.languageCode == 'ar');
    await pumpRider(
      t,
      RiderOrderScreen(
        order: RiderOrder.fromJson(card),
        actions: FakeActions([card]),
        onCall: onCall,
        onOpenMaps: onOpenMaps,
      ),
      locale: locale,
      height: height,
    );
  }

  testWidgets('the four parts of the door are on the card, in English', (
    t,
  ) async {
    await order(t, locale: const Locale('en'));
    expect(find.byKey(const Key('rider_door_details')), findsOneWidget);
    expect(find.text('Floor 3'), findsOneWidget);
    expect(find.text('Flat 7'), findsOneWidget);
    expect(find.text('Landmark: next to El Nour pharmacy'), findsOneWidget);
    expect(find.text("Customer's note"), findsOneWidget);
    expect(
      find.text("Doorbell doesn't work, call me when you arrive."),
      findsOneWidget,
    );
  });

  testWidgets(
    'the same four parts in Arabic, from the app and not the server',
    (t) async {
      await order(t, locale: const Locale('ar'));
      expect(find.text('دور 3'), findsOneWidget);
      expect(find.text('شقة 7'), findsOneWidget);
      expect(find.text('علامة مميزة: جنب صيدلية النور'), findsOneWidget);
      expect(find.text('ملاحظة العميل'), findsOneWidget);
      expect(find.text('الجرس مش شغال، كلّمني لما توصل.'), findsOneWidget);
    },
  );

  testWidgets('only the parts the card carries are drawn', (t) async {
    // An address saved before 0156, and a customer who filled in one box.
    await order(
      t,
      locale: const Locale('en'),
      json: card(addressFloor: '3'),
    );
    expect(find.byKey(const Key('rider_door_details')), findsOneWidget);
    expect(find.text('Floor 3'), findsOneWidget);
    expect(find.text('Flat 7'), findsNothing);
    expect(find.text("Customer's note"), findsNothing);
  });

  testWidgets('a card with no door at all draws no empty box', (t) async {
    await order(t, locale: const Locale('en'), json: card());
    expect(find.byKey(const Key('rider_door_details')), findsNothing);
  });

  testWidgets('the phone sits at the column start in Arabic, not far left', (
    t,
  ) async {
    // The digits keep their left-to-right order; the line still starts where
    // the column starts. A Text with a forced ltr direction alone aligned to
    // the left of a right-aligned card, so the number sat alone at the far
    // edge under a right-aligned name.
    await order(t, locale: const Locale('ar'));
    final phone = t.widget<Text>(find.text('+201000000002'));
    expect(phone.textDirection, TextDirection.ltr);
    expect(phone.textAlign, TextAlign.right);
  });

  testWidgets('a WhatsApp button sits beside the call button, for both stops', (
    t,
  ) async {
    final opened = <Uri>[];
    await order(
      t,
      locale: const Locale('en'),
      onCall: (_) {},
      onOpenMaps: opened.add,
      // the card is taller than a phone once the door is on it, and the
      // customer's buttons would otherwise sit below a lazy list's fold
      height: 1600,
    );
    // the vendor's branch and the customer: one each
    expect(find.byIcon(Icons.chat_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.call_rounded), findsNWidgets(2));
    await t.tap(find.byIcon(Icons.chat_rounded).first);
    expect(opened.single.toString(), 'https://wa.me/201000000001');
  });

  testWidgets('no number, no WhatsApp button', (t) async {
    // A card with no number on either stop, and a launcher that could open one:
    // the button is missing because the number is, not because the launcher is.
    // The same launcher draws two buttons on the normal card, so this test
    // fails if the feature is deleted as well as if the guard is dropped.
    final json = card();
    json['customer_phone'] = null;
    json['branch_phones'] = <String>[];
    await order(
      t,
      locale: const Locale('en'),
      json: json,
      onCall: (_) {},
      onOpenMaps: (_) {},
      height: 1600,
    );
    expect(find.byIcon(Icons.chat_rounded), findsNothing);
    // The premise of the fixture, so this cannot pass on a card that simply has
    // no numbers to call either: no call button is drawn for the same reason.
    // The positive control is the test above, where the same launcher and a
    // card with numbers draws two.
    expect(find.byIcon(Icons.call_rounded), findsNothing);
  });

  testWidgets('a number that cannot be opened hides only its own button', (
    t,
  ) async {
    // The customer's number is unusable and the branch's is fine: one chat, on
    // the branch. Asserting the count and not just the absence is what proves
    // the guard is selective rather than the control being gone.
    final json = card();
    json['customer_phone'] = '12345';
    await order(
      t,
      locale: const Locale('en'),
      json: json,
      onCall: (_) {},
      onOpenMaps: (_) {},
      height: 1600,
    );
    expect(find.byIcon(Icons.chat_rounded), findsOneWidget);
    // the call button is untouched: it dials whatever the card carries
    expect(find.byIcon(Icons.call_rounded), findsNWidgets(2));
  });
}

Map<String, dynamic> _doorCard(bool ar) => card(
  addressFloor: '3',
  addressApartment: '7',
  addressLandmark: ar ? 'جنب صيدلية النور' : 'next to El Nour pharmacy',
  addressNote: ar
      ? 'الجرس مش شغال، كلّمني لما توصل.'
      : "Doorbell doesn't work, call me when you arrive.",
);
