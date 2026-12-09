import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_wrap.dart';

/// Call and WhatsApp side by side. Each button exists only when its action
/// does, so a screen never shows a control that does nothing (the vendor page
/// and the order screens' support row share this widget).
void main() {
  testWidgets('both actions draw both buttons', (t) async {
    var calls = 0;
    var messages = 0;
    await t.pumpWidget(
      wrapForTest(
        AppContactActions(
          callLabel: 'Call',
          whatsAppLabel: 'WhatsApp',
          onCall: () => calls++,
          onWhatsApp: () => messages++,
        ),
      ),
    );

    await t.tap(find.text('Call'));
    await t.tap(find.text('WhatsApp'));

    expect(calls, 1);
    expect(messages, 1);
  });

  testWidgets('a missing action leaves its button out', (t) async {
    await t.pumpWidget(
      wrapForTest(
        const AppContactActions(callLabel: 'Call', whatsAppLabel: 'WhatsApp'),
      ),
    );

    expect(find.text('Call'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.byType(AppButton), findsNothing);
  });

  testWidgets('one action draws one full-width button', (t) async {
    await t.pumpWidget(
      wrapForTest(
        AppContactActions(
          callLabel: 'Call',
          whatsAppLabel: 'WhatsApp',
          onCall: () {},
        ),
      ),
    );

    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
  });
}
