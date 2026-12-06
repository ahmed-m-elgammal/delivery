import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_profile_view_model.dart';

import 'support/fake_account.dart';
import 'support/fake_orders.dart';

/// The profile screen's own read: the person and the contacts start together,
/// the screen goes ready once with both or without the contacts, and a contact
/// that misses the budget never appears afterwards.
///
/// The two properties pull against each other on purpose: the identity must not
/// wait on a request the screen can live without, and nothing may be inserted
/// under a rider who has started reading.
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

  test(
    'identity is ready inside the budget when the contacts never arrive',
    () async {
      final a = _SilentContacts();
      final v = RiderProfileViewModel(
        services: servicesFor(a),
        orders: FakeOrders([payload([], hasActivePart: false)]),
        supportBudget: const Duration(milliseconds: 5),
      );
      await v.load();
      expect(v.status, RiderProfileStatus.ready);
      expect(v.profile?.cleanName, 'Mona Ali');
      expect(v.support.whatsapp, isNull);
      v.dispose();
    },
  );

  test('contacts that miss the budget are not inserted later', () async {
    final a = _SilentContacts();
    final v = RiderProfileViewModel(
      services: servicesFor(a),
      orders: FakeOrders([payload([], hasActivePart: false)]),
      supportBudget: const Duration(milliseconds: 5),
    );
    final readyFrames = <String?>[];
    v.addListener(() {
      if (v.status == RiderProfileStatus.ready) {
        readyFrames.add(v.support.whatsapp);
      }
    });
    await v.load();
    // the read lands after the screen is up: it must be dropped, not painted
    a.contactsGate.complete(const RiderSupport(whatsapp: '201000000001'));
    await Future<void>.delayed(Duration.zero);
    expect(readyFrames, [
      null,
    ], reason: 'a contact that missed the budget is the pop-in the review saw');
    expect(v.support.whatsapp, isNull);
    v.dispose();
  });
}

/// Contacts that never resolve until the test says so.
class _SilentContacts extends FakeAccount {
  final contactsGate = Completer<RiderSupport>();

  @override
  Future<RiderSupport> loadSupport() => contactsGate.future;
}
