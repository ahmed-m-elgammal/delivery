// The job card and a chosen slot (0356): once a rider has taken a scheduled
// order, the card says when it is for, so he knows whether he is riding out now
// or at 19:00. The card is drawn from rider_card_json, which carries the slot,
// and the line is the same one the pool card shows before he takes it.
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

void main() {
  const slotIso = '2026-12-05T17:00:00+00:00';
  final slot = DateTime.parse(slotIso);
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
      RiderJobCard(
        job: RiderJob(
          orderId: 'o1',
          parts: [RiderOrder.fromJson(payload)],
        ),
        now: DateTime.parse('2026-12-05T16:05:00+00:00'),
      ),
      l,
    ));
    await t.pump();
  }

  testWidgets('a job for a chosen slot says when it is for', (t) async {
    await show(t, card(scheduledFor: slotIso), const Locale('en'));
    expect(find.text('Scheduled for $slotEn'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('and says it in Arabic', (t) async {
    await show(t, card(scheduledFor: slotIso), const Locale('ar'));
    expect(find.text('مجدول الساعة $slotAr'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a job for now grows no scheduled line at all', (t) async {
    await show(t, card(), const Locale('en'));
    expect(find.textContaining('Scheduled'), findsNothing);
    expect(find.textContaining('مجدول'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
