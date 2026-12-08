import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:location/src/data/map_first_tile_provider.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

/// A provider whose requests stay in flight until the test says otherwise, so
/// the first screen's shape - several requests at once - is what the wrapper is
/// driven with rather than one request at a time.
class _FakeProvider implements VectorTileProvider {
  final pending = <Completer<Uint8List>>[];
  final asked = <TileIdentity>[];

  /// Set to make the next call throw before it returns a future at all.
  var throwSynchronously = false;

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    if (throwSynchronously) throw StateError('no provider');
    asked.add(tile);
    final completer = Completer<Uint8List>();
    pending.add(completer);
    return completer.future;
  }

  @override
  int get maximumZoom => 15;

  @override
  int get minimumZoom => 0;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  TileProviderType get type => TileProviderType.vector;
}

final _bytes = Uint8List.fromList(<int>[1, 2, 3]);

/// Waits for a tile future without letting its error escape: the wrapper passes
/// errors on, which is the point, so every test has to catch them somewhere.
Future<void> _settle(Future<Uint8List> future) =>
    future.then<void>((_) {}, onError: (Object _) {});

void main() {
  // The first screen goes out as eight requests in one frame. Settling on
  // whichever finished first would take the spinner down on one transient
  // failure while seven tiles were still coming, which is the blank grid with
  // nothing saying more is on the way.
  test('one failure among eight leaves the other seven counted', () async {
    final fake = _FakeProvider();
    final provider = FirstTileProvider(fake);

    final futures = <Future<Uint8List>>[];
    for (var i = 0; i < 8; i++) {
      futures.add(provider.provide(TileIdentity(12, i, 2)));
    }
    expect(provider.outstanding, 8, reason: 'eight requests in flight');

    fake.pending[0].completeError(StateError('no bytes'));
    await _settle(futures[0]);

    expect(provider.outstanding, 7, reason: 'seven are still coming');
    expect(provider.arrived, isFalse, reason: 'an error is not an arrival');

    for (var i = 1; i < 8; i++) {
      fake.pending[i].complete(_bytes);
    }
    for (var i = 1; i < 8; i++) {
      await _settle(futures[i]);
    }
    expect(provider.outstanding, 0);
    expect(provider.arrived, isTrue);
  });

  // A broken archive: every request fails. The count reaching zero is what ends
  // the wait, and holding a spinner over a map that is throwing is the defect
  // this path exists for.
  test('the last request settling by failure ends the wait', () async {
    final fake = _FakeProvider();
    final provider = FirstTileProvider(fake);

    final first = provider.provide(TileIdentity(12, 1, 2));
    final second = provider.provide(TileIdentity(12, 1, 3));
    expect(provider.outstanding, 2);

    fake.pending[0].completeError(StateError('no bytes'));
    await _settle(first);
    expect(provider.outstanding, 1, reason: 'one still in flight');

    fake.pending[1].completeError(StateError('no bytes'));
    await _settle(second);

    expect(provider.outstanding, 0);
    expect(provider.arrived, isFalse, reason: 'nothing was drawn');
  });

  // A tile that arrives after a failure still counts. Otherwise the arrival
  // flag could stay false for a whole session, and the next thing built on it
  // would be told nothing was ever drawn.
  test('an arrival after a failure still reports', () async {
    final fake = _FakeProvider();
    final provider = FirstTileProvider(fake);

    final first = provider.provide(TileIdentity(12, 1, 2));
    final second = provider.provide(TileIdentity(12, 1, 3));

    fake.pending[0].completeError(StateError('no bytes'));
    await _settle(first);
    expect(provider.arrived, isFalse);

    fake.pending[1].complete(_bytes);
    await _settle(second);

    expect(provider.arrived, isTrue);
    expect(provider.outstanding, 0);
  });

  test('the listener sees every move of the count and the flag', () async {
    final fake = _FakeProvider();
    final seen = <String>[];
    final provider = FirstTileProvider(
      fake,
      onChanged: (outstanding, arrived) => seen.add('$outstanding/$arrived'),
    );

    final first = provider.provide(TileIdentity(12, 1, 2));
    final second = provider.provide(TileIdentity(12, 1, 3));
    fake.pending[0].complete(_bytes);
    await _settle(first);
    fake.pending[1].completeError(StateError('no bytes'));
    await _settle(second);

    expect(seen, <String>['1/false', '2/false', '1/true', '0/true']);
  });

  test('a warm start never reports anything, because nothing is requested',
      () async {
    final fake = _FakeProvider();
    final seen = <String>[];
    final provider = FirstTileProvider(
      fake,
      onChanged: (outstanding, arrived) => seen.add('$outstanding/$arrived'),
    );

    expect(provider.outstanding, 0);
    expect(provider.arrived, isFalse);
    expect(seen, isEmpty);
    expect(fake.asked, isEmpty);
  });

  test('an error is passed on unchanged, not swallowed', () async {
    final fake = _FakeProvider();
    final provider = FirstTileProvider(fake);

    final future = provider.provide(TileIdentity(12, 1, 2));
    fake.pending.single.completeError(StateError('range not satisfiable'));

    await expectLater(future, throwsA(isA<StateError>()));
    expect(provider.outstanding, 0);
  });

  // A provider that throws before it returns a future has still settled the
  // request. Counting it as outstanding for the session would hold the spinner
  // until the backstop took it down.
  test('a provider that throws before returning a future still settles',
      () async {
    final fake = _FakeProvider()..throwSynchronously = true;
    final provider = FirstTileProvider(fake);

    expect(
      () => provider.provide(TileIdentity(12, 1, 2)),
      throwsA(isA<StateError>()),
    );
    expect(provider.outstanding, 0);
    expect(provider.arrived, isFalse);
  });
}
