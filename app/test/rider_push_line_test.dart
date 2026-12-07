import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/features/rider/rider_push_line.dart';
import 'package:notifications/notifications.dart';

void main() {
  testWidgets('a push that opened the app says why, once', (tester) async {
    final pushed = ValueNotifier<PushMessage?>(null);
    addTearDown(pushed.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...NotificationsLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: NotificationsLocalizations.supportedLocales,
        home: Scaffold(
          body: RiderPushLine(pushed: pushed, child: const Text('rider home')),
        ),
      ),
    );
    await tester.pump();
    pushed.value = const PushMessage(type: 'rider_second_bag', orderId: 'abc');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Another bag is ready on the same order'), findsOneWidget);
    expect(pushed.value, isNull, reason: 'said once, then cleared');
  });
}
