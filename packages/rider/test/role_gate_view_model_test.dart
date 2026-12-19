import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

class _Access implements RiderAccessRepository {
  _Access(this._answer);

  final Future<RiderAccess> Function() _answer;
  int calls = 0;

  final freshArgs = <bool>[];

  @override
  Future<RiderAccess> check({bool fresh = false}) {
    calls++;
    freshArgs.add(fresh);
    return _answer();
  }
}

class _Store implements RiderSideStore {
  _Store([this.saved]);

  RiderSide? saved;

  @override
  Future<RiderSide?> read(String userId) async => saved;

  @override
  Future<void> write(String userId, RiderSide side) async {
    saved = side;
  }
}

/// A notifier that says how many listeners it holds, so a missed removal on
/// dispose is visible instead of silent. The real one is process-global, which
/// makes a leak here outlive every gate that ever listened to it.
class _CountingNotifier implements ValueListenable<bool> {
  @override
  bool value = false;
  int listeners = 0;
  final _inner = ValueNotifier<bool>(false);

  @override
  void addListener(VoidCallback listener) {
    listeners++;
    _inner.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listeners--;
    _inner.removeListener(listener);
  }

  void set(bool next) {
    value = next;
    _inner.value = next;
  }
}

void main() {
  RoleGateViewModel gate(
    RiderAccessRepository? access, {
    bool guest = false,
    bool fresh = false,
    RiderSideChoice? side,
    ValueListenable<bool>? roleUpdates,
  }) => RoleGateViewModel(
    access: access,
    isGuest: guest,
    fresh: fresh,
    side: side,
    roleUpdates: roleUpdates,
  );

  RiderSideChoice side(RiderSide? saved, [_Store? store]) => RiderSideChoice(
    store: store ?? _Store(saved),
    userId: () => 'user-1',
  );

  test('an approved rider who signs in opens the customer home', () async {
    final vm = gate(_Access(() async => RiderAccess.approved), fresh: true);
    expect(vm.destination, RoleGateDestination.checking);
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('an approved rider with no side memory never reaches the rider home: '
      'the row that switches is the only way across', () async {
    final vm = gate(_Access(() async => RiderAccess.approved));
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('an approved rider who chose the rider side opens the rider home on a '
      'session already open', () async {
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: side(RiderSide.rider),
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.rider);
  });

  test('a rider side kept from an earlier session is forgotten at sign-in, so '
      'the next launch cannot jump to the rider home', () async {
    final store = _Store(RiderSide.rider);
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      fresh: true,
      side: side(RiderSide.rider, store),
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
    // forgotten, not only overridden: a restore behind this sign-in reads it
    expect(store.saved, RiderSide.customer);
  });

  test('a customer, or a rider whose role is not approved, opens the customer '
      'home', () async {
    final vm = gate(_Access(() async => RiderAccess.notRider));
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a failed read opens the customer home, never the rider home', () async {
    final vm = gate(_Access(() async => throw Exception('offline')));
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  testWidgets('a read that never answers gives up and opens the customer '
      'home', (tester) async {
    final vm = gate(_Access(() => Completer<RiderAccess>().future));
    unawaited(vm.resolve());
    await tester.pump(const Duration(minutes: 1));
    expect(vm.destination, RoleGateDestination.customer);
    // the background re-check gives up the same way
    await tester.pump(const Duration(minutes: 1));
  });

  test(
    'a fresh sign-in asks for a fresh read, a restored session does not',
    () async {
      final signedIn = _Access(() async => RiderAccess.notRider);
      await gate(signedIn, fresh: true).resolve();
      expect(signedIn.freshArgs.first, isTrue);
      final restored = _Access(() async => RiderAccess.notRider);
      await gate(restored).resolve();
      expect(restored.freshArgs.first, isFalse);
    },
  );

  /// An access whose answer changes between the launch read and the re-check.
  _Access sequence(List<RiderAccess?> answers) {
    var i = 0;
    return _Access(() async {
      final next = answers[i < answers.length ? i++ : answers.length - 1];
      if (next == null) throw Exception('offline');
      return next;
    });
  }

  test('a customer approved since the device last looked stays on the customer '
      'home when the background check answers, and the rider side is offered',
      () async {
    final vm = gate(sequence([RiderAccess.notRider, RiderAccess.approved]));
    await vm.resolve();
    await Future<void>.delayed(Duration.zero);
    expect(vm.destination, RoleGateDestination.customer);
    expect(vm.isApproved, isTrue);
  });

  test(
    'a confirmed rider is not asked again, so no later answer can move the '
    'home',
    () async {
      final access = sequence([RiderAccess.approved, RiderAccess.notRider]);
      final vm = gate(access, side: side(RiderSide.rider));
      await vm.resolve();
      expect(vm.destination, RoleGateDestination.rider);
      await vm.recheck();
      expect(vm.destination, RoleGateDestination.rider);
      // the guard is the mechanism: the role is read once for a confirmed
      // rider, so the not-a-rider answer queued behind it is never consumed.
      // Without this line the test would pass whether the home moves or not.
      expect(access.calls, 1);
    },
  );

  test('a failed re-check leaves the customer home alone', () async {
    final vm = gate(sequence([RiderAccess.notRider, null]));
    await vm.resolve();
    await vm.recheck();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test(
    'a re-check after the app resumes offers a newly approved rider the side, '
    'and leaves the home where it is',
    () async {
      final vm = gate(
        sequence([
          RiderAccess.notRider, // launch read
          RiderAccess.notRider, // the background re-check
          RiderAccess.notRider, // first resume
          RiderAccess.approved, // second resume
        ]),
      );
      await vm.resolve();
      await vm.recheck();
      expect(vm.destination, RoleGateDestination.customer);
      expect(vm.isApproved, isFalse);
      await vm.recheck();
      expect(vm.destination, RoleGateDestination.customer);
      expect(vm.isApproved, isTrue);
    },
  );

  test('a fresh sign-in does not re-check behind its own fresh read', () async {
    final access = _Access(() async => RiderAccess.notRider);
    await gate(access, fresh: true).resolve();
    await Future<void>.delayed(Duration.zero);
    expect(access.calls, 1);
  });

  test('a guest is never re-checked', () async {
    final access = _Access(() async => RiderAccess.approved);
    final vm = gate(access, guest: true);
    await vm.resolve();
    await vm.recheck();
    expect(access.calls, 0);
  });

  test('a guest opens the customer home without asking', () async {
    final access = _Access(() async => RiderAccess.approved);
    final vm = gate(access, guest: true);
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
    expect(access.calls, 0);
  });

  test('a build with no role source opens the customer home', () async {
    final vm = gate(null);
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a role update after the read opens the rider side without moving the '
      'home', () async {
    final approved = _CountingNotifier();
    final vm = gate(
      _Access(() async => RiderAccess.notRider),
      side: side(RiderSide.rider),
      roleUpdates: approved,
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
    expect(vm.isApproved, isFalse);

    approved.set(true);
    expect(vm.isApproved, isTrue);
    // the home stays where it is: the row is still the only way across
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a guest is never moved by a role update', () async {
    final approved = _CountingNotifier();
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      guest: true,
      side: side(RiderSide.rider),
      roleUpdates: approved,
    );
    await vm.resolve();
    approved.set(true);
    expect(vm.isApproved, isFalse);
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a build with no role source is never moved by a role update', () async {
    final approved = _CountingNotifier();
    final vm = gate(null, side: side(RiderSide.rider), roleUpdates: approved);
    await vm.resolve();
    approved.set(true);
    expect(vm.isApproved, isFalse);
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a false role update does not take the rider side away: the latch is '
      'one-way on purpose', () async {
    final approved = _CountingNotifier();
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: side(RiderSide.rider),
      roleUpdates: approved,
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.rider);

    approved.set(false);
    expect(vm.isApproved, isTrue);
    expect(vm.destination, RoleGateDestination.rider);
  });

  test('the role listener is removed when the gate is disposed', () async {
    final approved = _CountingNotifier();
    final vm = gate(
      _Access(() async => RiderAccess.notRider),
      roleUpdates: approved,
    );
    await vm.resolve();
    expect(approved.listeners, 1);
    vm.dispose();
    expect(approved.listeners, 0);
    // and a late answer after dispose is harmless
    approved.set(true);
  });

  test('a false role update on a gate that is not approved opens nothing', () async {
    // The reachable path: the notifier is process-global and is not cleared on
    // sign-out, so a rider signs out with it true, the next account signs in,
    // resolve lands on the customer home and onResolved writes false. That
    // true-to-false notification must not latch an approval for an account that
    // is not a rider. Remove the value check and this test fails.
    final approved = _CountingNotifier()..set(true);
    final chosen = side(RiderSide.rider);
    final vm = gate(
      _Access(() async => RiderAccess.notRider),
      side: chosen,
      roleUpdates: approved,
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
    expect(vm.isApproved, isFalse);

    approved.set(false);
    expect(vm.isApproved, isFalse);
    expect(vm.destination, RoleGateDestination.customer);

    // and the rider side stays refused for this account
    await chosen.choose(RiderSide.rider);
    expect(vm.destination, RoleGateDestination.customer);
  });
}
