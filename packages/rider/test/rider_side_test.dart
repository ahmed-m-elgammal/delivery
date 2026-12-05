import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Access implements RiderAccessRepository {
  _Access(this._answer);

  final Future<RiderAccess> Function() _answer;

  @override
  Future<RiderAccess> check({bool fresh = false}) => _answer();
}

class _SideStore implements RiderSideStore {
  _SideStore([this.saved]);

  RiderSide? saved;
  bool failing = false;
  final writes = <RiderSide>[];

  @override
  Future<RiderSide?> read(String userId) async {
    if (failing) throw Exception('storage');
    return saved;
  }

  @override
  Future<void> write(String userId, RiderSide side) async {
    if (failing) throw Exception('storage');
    writes.add(side);
    saved = side;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  RiderSideChoice choice(_SideStore store, {String? user = 'user-1'}) =>
      RiderSideChoice(store: store, userId: () => user);

  RoleGateViewModel gate(
    RiderAccessRepository access, {
    RiderSideChoice? side,
    bool guest = false,
    bool fresh = true,
  }) => RoleGateViewModel(
    access: access,
    isGuest: guest,
    fresh: fresh,
    side: side,
  );

  test('the chosen side is kept on the device, past a new instance', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PrefsRiderSideStore();
    await store.write('user-1', RiderSide.customer);
    expect(await PrefsRiderSideStore().read('user-1'), RiderSide.customer);
    expect(await store.read('user-2'), isNull);
  });

  test('a second account on the same phone reads its own choice, not the '
      'first account\'s', () async {
    SharedPreferences.setMockInitialValues({});
    String? user = 'user-1';
    final side = RiderSideChoice(
      store: PrefsRiderSideStore(),
      userId: () => user,
    );

    await side.choose(RiderSide.customer);
    expect(await side.load(), RiderSide.customer);

    // The first account signs out and a second one signs in on the same phone.
    // Its own stored choice is what counts, and it has none yet.
    user = 'user-2';
    expect(await side.load(), isNull);
    expect(side.value, isNull);

    await side.choose(RiderSide.rider);
    expect(await side.load(), RiderSide.rider);

    // Each account keeps its own, and signing out leaves no side to route on.
    user = 'user-1';
    expect(await side.load(), RiderSide.customer);
    user = null;
    expect(await side.load(), isNull);
  });

  test('an approved rider who chose the customer app opens the customer '
      'home', () async {
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: choice(_SideStore(RiderSide.customer)),
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('an approved rider who never chose opens the customer home', () async {
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: choice(_SideStore()),
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a rider side kept on the device does not survive a sign-in', () async {
    final store = _SideStore(RiderSide.rider);
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: choice(store),
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
    // forgotten, so a restore behind this sign-in cannot land on rider either
    expect(store.saved, RiderSide.customer);
  });

  test('a remembered answer plus a recheck does not pull a rider back out of '
      'the customer app', () async {
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: choice(_SideStore(RiderSide.customer)),
      fresh: false,
    );
    await vm.resolve();
    await Future<void>.delayed(Duration.zero);
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('a choice of rider cannot open the rider home for a customer, at launch '
      'or afterwards', () async {
    final store = _SideStore(RiderSide.rider);
    final side = choice(store);
    final vm = gate(_Access(() async => RiderAccess.notRider), side: side);
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
    await side.choose(RiderSide.rider);
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('choosing a side moves the gate without a relaunch, both ways', () async {
    final side = choice(_SideStore());
    final vm = gate(_Access(() async => RiderAccess.approved), side: side);
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);

    await side.choose(RiderSide.customer);
    expect(vm.destination, RoleGateDestination.customer);
    expect(side.value, RiderSide.customer);

    await side.choose(RiderSide.rider);
    expect(vm.destination, RoleGateDestination.rider);
  });

  test('a failed write still moves this session', () async {
    final store = _SideStore()..failing = true;
    final side = choice(store);
    final vm = gate(_Access(() async => RiderAccess.approved), side: side);
    await vm.resolve();
    await side.choose(RiderSide.customer);
    expect(side.value, RiderSide.customer);
    expect(vm.destination, RoleGateDestination.customer);
  });

  test('no signed-in account reads nothing and writes nothing', () async {
    final store = _SideStore(RiderSide.customer);
    final side = choice(store, user: null);
    expect(await side.load(), isNull);
    await side.choose(RiderSide.rider);
    expect(store.writes, isEmpty);
    expect(side.value, RiderSide.rider);
  });

  test('a guest opens the customer home whatever the device remembers', () async {
    final vm = gate(
      _Access(() async => RiderAccess.approved),
      side: choice(_SideStore(RiderSide.rider)),
      guest: true,
    );
    await vm.resolve();
    expect(vm.destination, RoleGateDestination.customer);
  });
}
