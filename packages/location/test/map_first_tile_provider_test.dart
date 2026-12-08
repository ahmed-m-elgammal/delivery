import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:location/src/data/map_first_tile_provider.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

/// A provider that fails or answers on demand, so both of the wrapper's paths
/// are driven without a network, an archive or a map.
class _FakeProvider implements VectorTileProvider {
  _FakeProvider(this._outcomes);

  /// One entry per call: true fails, false answers. The last entry repeats.
  final List<bool> _outcomes;
  var _calls = 0;

  @override
  Future<Uint8List> provide(TileIdentity tile) {
    final index = _calls < _outcomes.length ? _calls : _outcomes.length - 1;
    _calls++;
    return _outcomes[index]
        ? Future<Uint8List>.error(StateError('no bytes'))
        : Future<Uint8List>.value(Uint8List.fromList(<int>[1, 2, 3]));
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

/// The callbacks, counted.
class _Counts {
  var requests = 0;
  var arrivals = 0;
  var failures = 0;

  FirstTileProvider wrap(_FakeProvider inner) => FirstTileProvider(
        inner,
        onRequest: () => requests++,
        onArrival: () => arrivals++,
        onFailure: () => failures++,
      );
}

void main() {
  // The path that had no test, and the one where a broken archive used to hold
  // the spinner for the whole backstop: a failed fetch must report itself as
  // finished, once, and must never be counted as an arrival.
  test('a first fetch that fails reports one failure and no arrival', () async {
    final counts = _Counts();
    final provider = counts.wrap(_FakeProvider(<bool>[true]));

    await expectLater(
      provider.provide(TileIdentity(12, 1, 2)),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      provider.provide(TileIdentity(12, 1, 3)),
      throwsA(isA<StateError>()),
    );

    expect(counts.requests, 1, reason: 'one request callback, not one per tile');
    expect(counts.failures, 1, reason: 'the first failure, reported once');
    expect(counts.arrivals, 0, reason: 'an error is not an arrival');
  });

  test('a first fetch that answers reports one arrival and no failure',
      () async {
    final counts = _Counts();
    final provider = counts.wrap(_FakeProvider(<bool>[false]));

    final first = await provider.provide(TileIdentity(12, 1, 2));
    await provider.provide(TileIdentity(12, 1, 3));

    expect(first, isNotEmpty);
    expect(counts.requests, 1);
    expect(counts.arrivals, 1);
    expect(counts.failures, 0);
  });

  test('a failure after an arrival is not reported again', () async {
    final counts = _Counts();
    final provider = counts.wrap(_FakeProvider(<bool>[false, true]));

    await provider.provide(TileIdentity(12, 1, 2));
    await expectLater(
      provider.provide(TileIdentity(12, 1, 3)),
      throwsA(isA<StateError>()),
    );

    expect(counts.requests, 1);
    expect(counts.arrivals, 1);
    expect(counts.failures, 0, reason: 'the first outcome is the one that counts');
  });

  test('an error is passed on unchanged, not swallowed', () async {
    final counts = _Counts();
    final provider = counts.wrap(_FakeProvider(<bool>[true]));

    await expectLater(
      provider.provide(TileIdentity(12, 1, 2)),
      throwsA(isA<StateError>()),
    );
    expect(counts.failures, 1);
  });
}
