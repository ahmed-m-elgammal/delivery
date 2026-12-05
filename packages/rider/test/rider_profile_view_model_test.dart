import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_profile_view_model.dart';

import 'support/fake_account.dart';
import 'support/fake_orders.dart';

/// The profile screen's own read: the person, then their contacts, and no
/// frame in between where the screen is ready but the support rows are not.
void main() {
  RiderProfileViewModel profile(FakeAccount a) => RiderProfileViewModel(
    services: servicesFor(a),
    orders: FakeOrders([payload([], hasActivePart: false)]),
  );

  test('ready is not announced before the contacts are read', () async {
    final a = FakeAccount(
      support: const RiderSupport(whatsapp: '201000000001'),
    );
    final v = profile(a);
    final readyFrames = <String?>[];
    v.addListener(() {
      if (v.status == RiderProfileStatus.ready) {
        readyFrames.add(v.support.whatsapp);
      }
    });
    await v.load();
    expect(readyFrames, isNotEmpty);
    expect(
      readyFrames.first,
      '201000000001',
      reason: 'a ready frame without the contacts is the pop-in the review saw',
    );
  });

  test('the profile still arrives when there are no contacts at all', () async {
    final v = profile(FakeAccount());
    await v.load();
    expect(v.status, RiderProfileStatus.ready);
    expect(v.support.whatsapp, isNull);
    expect(v.canWhatsapp, isFalse);
  });
}
