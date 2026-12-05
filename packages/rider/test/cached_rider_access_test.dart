import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source implements RiderAccessRepository {
  _Source(this._answer);

  final Future<RiderAccess> Function() _answer;
  int calls = 0;

  @override
  Future<RiderAccess> check({bool fresh = false}) {
    calls++;
    return _answer();
  }
}

class _Store implements RiderAccessStore {
  final saved = <String, RiderAccess>{};
  bool failing = false;

  @override
  Future<RiderAccess?> read(String userId) async {
    if (failing) throw Exception('storage');
    return saved[userId];
  }

  @override
  Future<void> write(String userId, RiderAccess access) async {
    if (failing) throw Exception('storage');
    saved[userId] = access;
  }
}

void main() {
  late _Store store;
  String? user;
  CachedRiderAccess cached(_Source source) =>
      CachedRiderAccess(source: source, store: store, userId: () => user);

  setUp(() {
    store = _Store();
    user = 'u1';
  });

  test('with nothing remembered it reads the backend and remembers', () async {
    final source = _Source(() async => RiderAccess.approved);
    expect(await cached(source).check(), RiderAccess.approved);
    expect(store.saved['u1'], RiderAccess.approved);
  });

  test('a remembered answer does not wait for the backend', () async {
    store.saved['u1'] = RiderAccess.notRider;
    final never = Completer<RiderAccess>();
    final source = _Source(() => never.future);
    expect(await cached(source).check(), RiderAccess.notRider);
    expect(source.calls, 0, reason: 'the gate asks, not the cache');
  });

  test('a fresh check ignores the memory', () async {
    store.saved['u1'] = RiderAccess.approved;
    final source = _Source(() async => RiderAccess.notRider);
    expect(await cached(source).check(fresh: true), RiderAccess.notRider);
    expect(store.saved['u1'], RiderAccess.notRider, reason: 'and remembers it');
  });

  test('another account does not inherit the memory', () async {
    store.saved['u1'] = RiderAccess.approved;
    user = 'u2';
    final source = _Source(() async => RiderAccess.notRider);
    expect(await cached(source).check(), RiderAccess.notRider);
  });

  test(
    'with no signed-in account it asks the backend and remembers nothing',
    () async {
      user = null;
      final source = _Source(() async => RiderAccess.notRider);
      expect(await cached(source).check(), RiderAccess.notRider);
      expect(store.saved, isEmpty);
    },
  );

  test('a failing backend with no memory throws, so the gate falls to '
      'the customer home', () async {
    final source = _Source(() async => throw Exception('offline'));
    await expectLater(cached(source).check(), throwsException);
  });

  test('a broken device memory only costs a read', () async {
    store.failing = true;
    final source = _Source(() async => RiderAccess.approved);
    expect(await cached(source).check(), RiderAccess.approved);
  });

  test('the preferences store keeps one answer per account', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = PrefsRiderAccessStore();
    expect(await prefs.read('u1'), isNull);
    await prefs.write('u1', RiderAccess.approved);
    await prefs.write('u2', RiderAccess.notRider);
    expect(await prefs.read('u1'), RiderAccess.approved);
    expect(await prefs.read('u2'), RiderAccess.notRider);
  });
}
