import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';

class _Access implements RiderAccessRepository {
  _Access(this._answer);

  final Future<RiderAccess> Function() _answer;

  @override
  Future<RiderAccess> check({bool fresh = false}) => _answer();
}

/// One notifier wired to both ends, the way production wires it: the gate
/// listens to it and the gate's own onResolved writes back into it. It counts
/// its listeners so the setup line cannot be tidied away into silence.
class _SharedNotifier implements ValueListenable<bool> {
  bool _value = false;
  int listeners = 0;
  final _inner = ValueNotifier<bool>(false);

  @override
  bool get value => _value;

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
    _value = next;
    _inner.value = next;
  }

  void dispose() => _inner.dispose();
}

class _Store implements RiderSideStore {
  _Store(this.saved);

  RiderSide? saved;

  @override
  Future<RiderSide?> read(String userId) async => saved;

  @override
  Future<void> write(String userId, RiderSide side) async {
    saved = side;
  }
}

Widget _app(
  RiderAccessRepository? access, {
  bool guest = false,
  bool fresh = false,
  RiderSideChoice? side,
  ValueListenable<bool>? roleUpdates,
  void Function(bool)? onResolved,
  required List<String> built,
}) => MaterialApp(
  localizationsDelegates: const [
    ...RiderLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: RiderLocalizations.supportedLocales,
  home: RoleGate(
    access: access,
    isGuest: guest,
    fresh: fresh,
    side: side,
    roleUpdates: roleUpdates,
    onResolved: onResolved,
    customerHome: (_) {
      built.add('customer');
      return const Text('customer home');
    },
    riderHome: (_) {
      built.add('rider');
      return const Text('rider home');
    },
  ),
);

void main() {
  testWidgets('a customer approved while the app is open crosses to the rider '
      'side on the first tap, without a resume', (t) async {
    // The bug: a code redeemed with the app open tells the profile's row, the
    // row appears, and the tap behind it is refused because the gate still
    // holds the answer it resolved before the code existed. Nothing here
    // background the app: this is the first tap, on the screen the customer is
    // looking at.
    final built = <String>[];
    final approved = ValueNotifier<bool>(false);
    addTearDown(approved.dispose);
    final side = RiderSideChoice(store: _Store(null), userId: () => 'user-1');
    await t.pumpWidget(
      _app(
        _Access(() async => RiderAccess.notRider),
        side: side,
        roleUpdates: approved,
        built: built,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);

    // the code is redeemed: the request row sets the notifier the gate reads.
    // The gate follows it, and nothing moves on its own: the home it is on stays
    // and the rider home is not built behind the customer's back.
    approved.value = true;
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    expect(find.text('rider home'), findsNothing);
    expect(built, isNot(contains('rider')));

    // the row's tap
    await side.choose(RiderSide.rider);
    await t.pump();
    await t.pump();
    expect(find.text('rider home'), findsOneWidget);
  });

  testWidgets('a customer whose role was never updated is still refused at the '
      'rider side', (t) async {
    // The guard in _onSideChanged: choosing the rider side is not enough, the
    // gate has to have been told the account is a rider.
    final built = <String>[];
    final approved = ValueNotifier<bool>(false);
    addTearDown(approved.dispose);
    final side = RiderSideChoice(store: _Store(null), userId: () => 'user-1');
    await t.pumpWidget(
      _app(
        _Access(() async => RiderAccess.notRider),
        side: side,
        roleUpdates: approved,
        built: built,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);

    await side.choose(RiderSide.rider);
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    expect(find.text('rider home'), findsNothing);
  });

  testWidgets('a customer approved while the app was away stays on the customer '
      'home when it comes back, and the rider side is offered', (t) async {
    final built = <String>[];
    final resolved = <bool>[];
    var answer = RiderAccess.notRider;
    await t.pumpWidget(
      _app(
        _Access(() async => answer),
        onResolved: resolved.add,
        built: built,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    expect(resolved.last, isFalse);
    answer = RiderAccess.approved;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    expect(resolved.last, isTrue);
  });

  testWidgets('an approved rider lands on the customer home and the rider home '
      'is never built', (t) async {
    final built = <String>[];
    await t.pumpWidget(
      _app(
        _Access(() async => RiderAccess.approved),
        fresh: true,
        built: built,
      ),
    );
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    expect(built, ['customer']);
  });

  testWidgets('an approved rider who chose the rider side lands on the rider '
      'home', (t) async {
    final built = <String>[];
    await t.pumpWidget(
      _app(
        _Access(() async => RiderAccess.approved),
        side: RiderSideChoice(
          store: _Store(RiderSide.rider),
          userId: () => 'user-1',
        ),
        built: built,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('rider home'), findsOneWidget);
    expect(built, ['rider']);
  });

  testWidgets('a customer lands on the customer home and the rider home is '
      'never built', (t) async {
    final built = <String>[];
    await t.pumpWidget(
      _app(_Access(() async => RiderAccess.notRider), built: built),
    );
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    expect(built, ['customer']);
  });

  testWidgets('a failed role read lands on the customer home', (t) async {
    final built = <String>[];
    await t.pumpWidget(
      _app(_Access(() async => throw Exception('offline')), built: built),
    );
    await t.pump();
    expect(built, ['customer']);
  });

  testWidgets('neither home is built while the role is being read', (t) async {
    final built = <String>[];
    final pending = Completer<RiderAccess>();
    await t.pumpWidget(_app(_Access(() => pending.future), built: built));
    await t.pump();
    expect(built, isEmpty);
    expect(find.text('Checking your account'), findsOneWidget);
    pending.complete(RiderAccess.approved);
    await t.pump();
    expect(built, ['customer']);
  });

  testWidgets('a guest never reaches the rider home, even when the role '
      'source would say approved', (t) async {
    final built = <String>[];
    await t.pumpWidget(
      _app(
        _Access(() async => RiderAccess.approved),
        guest: true,
        built: built,
      ),
    );
    await t.pump();
    expect(built, ['customer']);
  });

  testWidgets('the production loop settles: the gate writes the notifier it '
      'listens to', (t) async {
    // In the app the same notifier is both the gate's source and the target of
    // its onResolved, so the gate writes into what it is listening to, inside
    // its own notification. That loop has to settle, and it has to end with the
    // account where the role says it belongs.
    final built = <String>[];
    // starts true, the way a notifier left over from an earlier session can:
    // the gate then writes a different value into the thing it is listening to,
    // which is the case that actually re-enters. With it starting false the
    // gate would only ever write back the value already there, and
    // ValueNotifier suppresses an equal set, so onResolved could be null and
    // this test would still pass.
    final shared = _SharedNotifier()..set(true);
    addTearDown(shared.dispose);
    final side = RiderSideChoice(store: _Store(null), userId: () => 'user-1');
    await t.pumpWidget(
      _app(
        _Access(() async => RiderAccess.notRider),
        side: side,
        roleUpdates: shared,
        onResolved: shared.set,
        built: built,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    // onResolved wrote the account's real answer into the notifier the gate is
    // listening to, and the gate stayed where that answer says it belongs
    expect(shared.value, isFalse);
    expect(shared.listeners, 1);

    // the code is redeemed: the row writes the same notifier the gate reads
    shared.set(true);
    await t.pump();
    await t.pump();
    expect(shared.value, isTrue);
    expect(find.text('customer home'), findsOneWidget);
    expect(shared.listeners, 1);

    await side.choose(RiderSide.rider);
    await t.pump();
    await t.pump();
    expect(find.text('rider home'), findsOneWidget);
    expect(shared.value, isTrue);
    expect(shared.listeners, 1);
  });
}
