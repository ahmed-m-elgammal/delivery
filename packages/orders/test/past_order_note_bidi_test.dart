import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// The note on a past order is free text the backend rendered, and a note that
/// carries a number next to Arabic is where a right-to-left line reorders it.
/// "ring the bell at 12" in an Arabic card otherwise reads "12 at bell the ring".
void main() {
  const note = 'ring the bell at 12';

  testWidgets('in Arabic a Latin note keeps its own order', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(
          body: PastOrderCard(
            order: PastOrderSummary(
              vendorNameEn: 'Abu Tarek',
              vendorNameAr: 'أبو طارق',
              date: DateTime(2025, 12, 3),
              itemCount: 2,
              totalPiasters: 9500,
              noteEn: note,
              noteAr: note,
            ),
            onOrderAgain: (_) {},
          ),
        ),
      ),
    );
    expect(
      Directionality.of(tester.element(find.byType(PastOrderCard))),
      TextDirection.rtl,
    );
    final text = tester.widget<Text>(find.text(note));
    expect(text.textDirection, TextDirection.ltr);
  });
}
