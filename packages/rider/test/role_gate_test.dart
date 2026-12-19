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
}
