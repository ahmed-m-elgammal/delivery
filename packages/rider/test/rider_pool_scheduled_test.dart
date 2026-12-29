// The pool card and a chosen slot. A home kitchen takes orders for a time
// (0342, 0352), and the part only reaches the pool at its release (0355), an
// hour before the slot. So the card a rider decides on can be for now or for
// 19:00, and until now it said neither: the rider read the food cash and the
// ready clock and took a 7pm order at 6pm as if it were for now.
//
// The time is the app's own clock format, the one the job card already prints
// for the same slot (0356), so both cards of one order read the same.
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_pool.dart';

void main() {

  // 19:00 in Cairo, which is what the mom and the rider both work in. The card
  // prints the phone's own clock, so the expectation is built the same way.
  const slotIso = '2026-12-05T17:00:00+00:00';
  final slot = DateTime.parse(slotIso);
  // built in setUpAll: DateFormat has no locale data until it is initialized,
  // and the app initializes it at boot
  late final String slotEn;
  late final String slotAr;

  setUpAll(() async {
    await initializeDateFormatting();
    slotEn = AppDateFormat.time(slot.toLocal(), 'en');
    slotAr = AppDateFormat.time(slot.toLocal(), 'ar');
  });

  Widget host(Widget child, Locale l) => MaterialApp(
    locale: l,
    theme: brandTestTheme(),
    localizationsDelegates: RiderLocalizations.localizationsDelegates,
    supportedLocales: RiderLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );

  Future<void> show(WidgetTester t, Map<String, dynamic> payload, Locale l) async {
    await t.pumpWidget(host(
      RiderPoolCard(
        order: RiderPoolOrder.fromJson(payload),
        now: DateTime.parse('2026-12-05T16:05:00+00:00'),
        onClaim: () {},
      ),
      l,
    ));
    await t.pump();
  }

  testWidgets('a pool card for a chosen slot says when it is for', (t) async {
    await show(
      t,
      poolCard(scheduledFor: slotIso),
      const Locale('en'),
    );
    expect(find.text('Scheduled for $slotEn'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('and says it in Arabic, right to left', (t) async {
    await show(t, poolCard(scheduledFor: slotIso), const Locale('ar'));
    expect(find.text('مجدول الساعة $slotAr'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('an order for now grows no scheduled line at all', (t) async {
    // no empty field, no dash and no "as soon as possible" where there was
    // nothing: the card reads exactly as it did before this line existed
    await show(t, poolCard(), const Locale('en'));
    expect(find.textContaining('Scheduled'), findsNothing);
    expect(find.textContaining('مجدول'), findsNothing);
    // the rest of the card is untouched
    expect(find.textContaining('Ready'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  test('the pool order reads the slot the server sends, and null without one', () {
    final scheduled = RiderPoolOrder.fromJson(poolCard(scheduledFor: slotIso));
    // the same instant, in the phone's own clock the card prints
    expect(scheduled.scheduledFor!.isAtSameMomentAs(slot), isTrue);
    expect(scheduled.scheduledFor!.isUtc, isFalse);
    expect(RiderPoolOrder.fromJson(poolCard()).scheduledFor, isNull);
  });
}
