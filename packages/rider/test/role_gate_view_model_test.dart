import 'dart:async';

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

void main() {
  RoleGateViewModel gate(
    RiderAccessRepository? access, {
    bool guest = false,
    bool fresh = false,
  }) => RoleGateViewModel(access: access, isGuest: guest, fresh: fresh);

  test('an approved rider opens the rider home', () async {
    final vm = gate(_Access(() async => RiderAccess.approved));
    expect(vm.destination, RoleGateDestination.checking);
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.rider);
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

  test('a customer approved since the device last looked moves to the rider '
      'home when the background check answers', () async {
    final vm = gate(sequence([RiderAccess.notRider, RiderAccess.approved]));
    await vm.resolve();
    await Future<void>.delayed(Duration.zero);
    expect(vm.destination, RoleGateDestination.rider);
  });

  test(
    'a rider is not moved away when the re-check says not a rider',
    () async {
      final vm = gate(sequence([RiderAccess.approved, RiderAccess.notRider]));
      await vm.resolve();
      await vm.recheck();
      expect(vm.destination, RoleGateDestination.rider);
    },
  );

  test('a failed re-check leaves the customer home alone', () async {
    final vm = gate(sequence([RiderAccess.notRider, null]));
    await vm.resolve();
    await vm.recheck();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test(
    'a re-check after the app resumes moves a newly approved rider',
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
      await vm.recheck();
      expect(vm.destination, RoleGateDestination.rider);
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
}
