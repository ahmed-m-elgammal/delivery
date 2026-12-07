import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_notifications_row.dart';

import 'support/account_harness.dart';

/// The phone's answer, scripted: [allowed] is what it allows now, [grants] is
/// what it answers when asked.
class _Phone implements RiderNotifications {
  _Phone({this.allowed = false, this.grants = true, this.refused = false});

  bool allowed;
  bool grants;

  /// True when the phone refused in an earlier session.
  bool refused;
  int asked = 0;

  @override
  Future<bool> enabled() async => allowed;

  @override
  Future<bool> blocked() async => refused;

  @override
  Future<bool> setEnabled({required bool enabled}) async {
    asked++;
    if (enabled && !grants) return false;
    allowed = enabled;
    return allowed;
  }
}

void main() {
  testWidgets('the switch shows what the phone allows', (tester) async {
    final phone = _Phone(allowed: false);
    await pumpRider(
      tester,
      Scaffold(body: RiderNotificationsRow(notifications: phone)),
    );
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(phone.asked, 0, reason: 'reading the state asks nothing');
  });

  testWidgets('turning it on asks the phone and follows the answer', (
    tester,
  ) async {
    final phone = _Phone();
    await pumpRider(
      tester,
      Scaffold(body: RiderNotificationsRow(notifications: phone)),
    );
    await tester.pump();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(phone.asked, 1);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('Notifications are off in the phone\'s settings'), findsNothing);
  });

  testWidgets('a refusal leaves it off and says where to allow it', (
    tester,
  ) async {
    final phone = _Phone(grants: false);
    await pumpRider(
      tester,
      Scaffold(body: RiderNotificationsRow(notifications: phone)),
    );
    await tester.pump();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(
      find.text('Notifications are off in the phone\'s settings'),
      findsOneWidget,
    );
  });

  testWidgets('a refusal from an earlier session shows on sight', (
    tester,
  ) async {
    final phone = _Phone(refused: true);
    await pumpRider(
      tester,
      Scaffold(body: RiderNotificationsRow(notifications: phone)),
    );
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(phone.asked, 0, reason: 'nothing is asked again');
    expect(
      find.text('Notifications are off in the phone\'s settings'),
      findsOneWidget,
    );
  });

  testWidgets('and says it in Egyptian Arabic', (tester) async {
    final phone = _Phone(grants: false);
    await pumpRider(
      tester,
      Scaffold(body: RiderNotificationsRow(notifications: phone)),
      locale: const Locale('ar'),
    );
    await tester.pump();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(find.text('الإشعارات مقفولة من إعدادات الموبايل'), findsOneWidget);
  });
}
