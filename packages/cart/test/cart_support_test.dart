import 'package:flutter_test/flutter_test.dart';
import 'package:help/help.dart';
import 'package:material_ui/material_ui.dart';

import 'cart_test_pump.dart';

/// The cart's footer support row (tasks 5.13, rules-v1 6.2): Call and
/// WhatsApp reach the number the dashboard sets, and a build with no number
/// shows no row at all rather than a line that does nothing.
void main() {
  // tall enough that the footer is laid out without scrolling
  const phone = Size(1170, 6000);

  testWidgets('footer offers Call and WhatsApp when a number is set', (
    t,
  ) async {
    final opened = <Uri>[];
    await pumpCart(
      t,
      const Locale('en'),
      empty: false,
      size: phone,
      support: const SupportContacts('+201025846123'),
      onOpenLink: opened.add,
    );

    expect(find.text('Need help?'), findsOneWidget);
    await t.tap(find.text('Call us'));
    expect(opened.last.toString(), 'tel:+201025846123');

    await t.tap(find.text('WhatsApp us'));
    expect(opened.last.host, 'wa.me');
    expect(opened.last.path, '/201025846123');
    // before the order exists there is no number to quote
    expect(opened.last.queryParameters['text'], 'Hi, I need help with my order');
  });

  testWidgets('no number draws no help row at all', (t) async {
    await pumpCart(t, const Locale('en'), empty: false, size: phone);

    expect(find.text('Need help?'), findsNothing);
    expect(find.text('Call us'), findsNothing);
    expect(find.text('WhatsApp us'), findsNothing);
  });

  testWidgets('a build with no launcher draws no help row either', (t) async {
    await pumpCart(
      t,
      const Locale('en'),
      empty: false,
      size: phone,
      support: const SupportContacts('+201025846123'),
    );

    expect(find.text('Call us'), findsNothing);
    expect(find.text('WhatsApp us'), findsNothing);
  });
}
