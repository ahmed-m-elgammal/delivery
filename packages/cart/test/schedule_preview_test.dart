import 'package:cart/cart.dart';
import 'package:cart/src/presentation/checkout_schedule.dart';
import 'package:cart/src/presentation/widgets/schedule_choice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The time row once a slot is chosen, and the sheet that chooses it (0352),
/// in both languages, at the same phone width and brand fonts as the other
/// previews. These are the screenshots sent for review.
/// The server, answering with a fixed list (0354).
class _Slots implements ScheduleSlotSource {
  _Slots(this.slots);

  final List<DateTime> slots;

  @override
  Future<List<DateTime>> scheduleSlots(List<String> vendorIds) async => slots;
}

void main() {
  setUpAll(loadBrandFonts);

  const size = Size(1170, 4200);
  /// The instant every frame in this file is drawn at, and the instant the
  /// schedule judges a time by.
  ///
  /// A slot is a slot only if it is after the clock the setter reads. That clock
  /// used to be the wall clock while the pictures were drawn against this pinned
  /// one, so the two disagreed: at 20:30 UTC on 26 Dec the 20:30 slot stopped
  /// being one, the two cart frames lost their chosen time, and one tap and four
  /// hundred taps both drew the sheet as it opens - three frames, one picture,
  /// committed as a green run. Pinned, so the picture and the decision are about
  /// the same moment and cannot expire.
  final clock = DateTime(2026, 12, 26, 18, 7);
  final slot = DateTime(2026, 12, 26, 20, 30);

  CartViewModel viewModelOf(WidgetTester tester) =>
      tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;

  testWidgets('cart with a slot chosen, English', (tester) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    // the chosen time is drawn on the address step
    await tester.tap(find.text('Continue').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/cart_slot_en.png'),
    );
  });

  testWidgets('cart with a slot chosen, Arabic', (tester) async {
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: size,
      clock: () => clock,
    );
    viewModelOf(tester).setScheduledFor(slot);
    await tester.pumpAndSettle();
    await tester.tap(find.text('كمّل الطلب').first);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/cart_slot_ar.png'),
    );
  });

  /// The sheet on its own, with the clock pinned so the control's value and
  /// the clock time under it are the same every run.
  ///
  /// The times are the ones the server sends (0354): a pinned clock and a fixed
  /// list, so the pictures say what the customer would see at 18:07 with a 30
  /// minute floor and a shop that takes four more orders tonight.
  Future<void> sheet(
    WidgetTester tester,
    Locale locale,
    String name, {
    int steps = 0,
  }) async {
    final slots = [
      DateTime(2026, 12, 26, 19, 0),
      DateTime(2026, 12, 26, 19, 30),
      DateTime(2026, 12, 26, 20, 0),
      DateTime(2026, 12, 26, 20, 30),
    ];
    final schedule = CheckoutSchedule(
      source: _Slots(slots),
      onChanged: () {},
      clock: () => clock,
    );
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        debugShowCheckedModeBanner: false,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: StatefulBuilder(
          builder: (context, _) => Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ScheduleChoice(
                schedule: schedule,
                clock: () => clock,
                onOpen: () => schedule.load(const ['vendor-1']),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(AppChip));
    await tester.pumpAndSettle();
    for (var i = 0; i < steps; i++) {
      final plus = find.widgetWithIcon(IconButton, Icons.add_rounded);
      if (tester.widget<IconButton>(plus).onPressed == null) break;
      await tester.tap(plus);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('the sheet as it opens, English', (tester) async {
    await sheet(tester, const Locale('en'), 'cart_slot_sheet_en');
  });

  testWidgets('the sheet as it opens, Arabic', (tester) async {
    await sheet(tester, const Locale('ar'), 'cart_slot_sheet_ar');
  });

  testWidgets('the sheet one step in, English', (tester) async {
    await sheet(tester, const Locale('en'), 'cart_slot_step_en', steps: 1);
  });

  testWidgets('the sheet one step in, Arabic', (tester) async {
    await sheet(tester, const Locale('ar'), 'cart_slot_step_ar', steps: 1);
  });

  testWidgets('the sheet at its last step, English', (tester) async {
    await sheet(tester, const Locale('en'), 'cart_slot_max_en', steps: 400);
  });

  testWidgets('the sheet at its last step, Arabic', (tester) async {
    await sheet(tester, const Locale('ar'), 'cart_slot_max_ar', steps: 400);
  });
}
