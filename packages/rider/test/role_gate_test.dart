import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';

class _Access implements RiderAccessRepository {
  _Access(this._answer);

  final Future<RiderAccess> Function() _answer;

  @override
  Future<RiderAccess> check({bool fresh = false}) => _answer();
}

Widget _app(
  RiderAccessRepository? access, {
  bool guest = false,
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
    fresh: false,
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
  testWidgets('a customer approved while the app was away moves to the rider '
      'home when it comes back', (t) async {
    final built = <String>[];
    var answer = RiderAccess.notRider;
    await t.pumpWidget(_app(_Access(() async => answer), built: built));
    await t.pump();
    await t.pump();
    expect(find.text('customer home'), findsOneWidget);
    answer = RiderAccess.approved;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump();
    expect(find.text('rider home'), findsOneWidget);
  });

  testWidgets('an approved rider lands on the rider home only', (t) async {
    final built = <String>[];
    await t.pumpWidget(
      _app(_Access(() async => RiderAccess.approved), built: built),
    );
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
    expect(built, ['rider']);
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
