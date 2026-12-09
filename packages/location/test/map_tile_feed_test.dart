import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

/// A provider that answers however the test says, and counts what it was asked.
class _FakeTiles implements VectorTileProvider {
  bool fail = true;
  int asked = 0;

  @override
  Future<Uint8List> provide(TileIdentity tile) async {
    asked++;
    if (fail) throw StateError('no tiles');
    return Uint8List.fromList(const <int>[0]);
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

void main() {
  testWidgets('every request settling with nothing drawn is a failure, but '
      'not until the condition has held for a settle window', (tester) async {
    final feed = MapTileFeed();
    var changes = 0;
    feed.onChanged = (_, _) => changes++;

    // A first request that fails, with no second one behind it: the instant
    // between "outstanding" going to zero and anything else happening must not
    // be reported as a failed map.
    final provider = feed.source(_FakeTiles());
    final pending = provider.provide(TileIdentity(12, 2432, 1674));
    await expectLater(pending, throwsA(isA<StateError>()));
    expect(feed.allFailed, isTrue);
    expect(feed.tilesFailed, isFalse);

    await tester.pump(const Duration(milliseconds: 400));
    expect(feed.tilesFailed, isTrue);
    expect(changes, greaterThan(1));
  });

  testWidgets('a request that comes back disarms it', (tester) async {
    final feed = MapTileFeed();
    final tiles = _FakeTiles();
    final provider = feed.source(tiles);

    tiles.fail = false;
    await provider.provide(TileIdentity(12, 2432, 1674));
    await tester.pump(const Duration(milliseconds: 400));

    expect(feed.allFailed, isFalse);
    expect(feed.tilesFailed, isFalse);
  });

  testWidgets('a retry starts the counts over and clears the notice', (
    tester,
  ) async {
    final feed = MapTileFeed();
    final provider = feed.source(_FakeTiles());
    await expectLater(
      provider.provide(TileIdentity(12, 2432, 1674)),
      throwsA(isA<StateError>()),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(feed.tilesFailed, isTrue);
    final attempt = feed.attempt;

    feed.reset();

    expect(feed.tilesFailed, isFalse);
    expect(feed.requests, 0);
    expect(feed.attempt, attempt + 1);
  });
}
