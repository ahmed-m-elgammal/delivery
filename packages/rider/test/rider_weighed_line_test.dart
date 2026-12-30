import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// Selling by the kilo reaches the rider's card.
///
/// 0369 writes the amount a weighed line was bought at (order_items
/// .ordered_grams, the amount times the quantity) and the customer picks it in
/// the cart. The rider's line carried the name, the variant, the note and the
/// quantity only, so a rider collecting 500 g and one collecting 1 kg were told
/// exactly the same thing: "1 × Egyptian rice". He has to see the amount before
/// he picks the bag.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> show(
    WidgetTester t,
    List<Map<String, dynamic>> lines, {
    Locale locale = const Locale('en'),
  }) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final json = card();
    json['lines'] = lines;
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(json),
          actions: FakeActions([card()]),
          onCall: null,
        ),
      ),
    );
    await t.pump();
  }

  /// One weighed line as rider_card_json sends it: the name, the count and the
  /// amount the customer picked.
  Map<String, dynamic> weighed(int grams) => {
    'name_ar': 'أرز',
    'name_en': 'Egyptian rice',
    'quantity': 1,
    'ordered_grams': grams,
  };

  testWidgets('the rider reads 500 g on the line he collects', (t) async {
    await show(t, [weighed(500)]);
    await t.scrollUntilVisible(find.text('1 × Egyptian rice'), 120);
    expect(find.text('1 × Egyptian rice'), findsOneWidget);
    expect(find.text('500 g'), findsOneWidget);
  });

  testWidgets('a kilo reads as a kilo, not as 1000 g', (t) async {
    await show(t, [weighed(1000)]);
    await t.scrollUntilVisible(find.text('1 × Egyptian rice'), 120);
    expect(find.text('1 kg'), findsOneWidget);
  });

  testWidgets('the Arabic line carries the amount too', (t) async {
    await show(t, [weighed(500)], locale: const Locale('ar'));
    await t.scrollUntilVisible(find.text('1 × أرز'), 120);
    expect(find.text('500 جم'), findsOneWidget);
  });

  testWidgets('two bags show what one weighs, not the line total', (t) async {
    // ordered_grams is the amount TIMES the quantity (0369 writes w.grams *
    // l.qty), and the line already starts with the count. A packer reading
    // "2 x Vine tomatoes / 1 kg" puts two kilos in the bag, and the customer's
    // cart shows the per-unit amount beside the same "2 x", so one order would
    // read 500 g in the cart and a kilo on the rider's phone.
    await show(t, [
      {
        'name_ar': 'طماطم بلدي',
        'name_en': 'Vine tomatoes',
        'quantity': 2,
        'ordered_grams': 1000,
      },
    ]);
    await t.scrollUntilVisible(find.text('2 × Vine tomatoes'), 120);
    expect(find.text('500 g'), findsOneWidget);
    expect(find.text('1 kg'), findsNothing);
  });

  testWidgets('a total that does not divide shows no amount, not a rounded one', (
    t,
  ) async {
    // 0369 writes w.grams * l.qty, so a stored total always divides by the
    // count. A row that does not - a hand-written one, or a writer added later
    // that forgets the rule - has no per-unit amount to print, and a rounded
    // one is a number the rider would weigh to. The card says nothing instead.
    await show(t, [
      {
        'name_ar': 'طماطم بلدي',
        'name_en': 'Vine tomatoes',
        'quantity': 2,
        'ordered_grams': 1001,
      },
    ]);
    await t.scrollUntilVisible(find.text('2 × Vine tomatoes'), 120);
    expect(find.textContaining('500'), findsNothing);
    expect(find.textContaining('501'), findsNothing);
    expect(find.textContaining('1001'), findsNothing);
    expect(find.textContaining(' g'), findsNothing);
  });

  testWidgets('a zero amount is no amount, not "0 g"', (t) async {
    // 0369 leaves the column NULL for a piece line and weight_options.grams is
    // checked > 0, so no write can produce a zero today. The card still refuses
    // to print one: a zero is a wrong weight, not a missing one, and the next
    // writer of that column must not be able to put "0 g" on a packer's card.
    await show(t, [weighed(0)]);
    await t.scrollUntilVisible(find.text('1 × Egyptian rice'), 120);
    expect(find.textContaining('0 g'), findsNothing);
  });

  testWidgets('a negative amount is no amount either', (t) async {
    await show(t, [weighed(-500)]);
    await t.scrollUntilVisible(find.text('1 × Egyptian rice'), 120);
    expect(find.textContaining('500 g'), findsNothing);
    expect(find.textContaining('-500'), findsNothing);
  });

  testWidgets('a line sold by the piece says no amount', (t) async {
    await show(t, [
      {'name_ar': 'كفتة', 'name_en': 'Kofta', 'quantity': 2},
    ]);
    await t.scrollUntilVisible(find.text('2 × Kofta'), 120);
    expect(find.textContaining(' g'), findsNothing);
    expect(find.textContaining(' كجم'), findsNothing);
  });
}
