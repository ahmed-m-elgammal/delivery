import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

/// A provider that never answers. These tests are about the open and the style,
/// not about the tiles, and a tile that never arrives keeps the feed quiet.
class _NoTiles implements VectorTileProvider {
  @override
  Future<Uint8List> provide(TileIdentity tile) => Completer<Uint8List>().future;

  @override
  int get maximumZoom => 15;

  @override
  int get minimumZoom => 0;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  TileProviderType get type => TileProviderType.vector;
}

typedef _Style = ({vtr.Theme theme, int? placeholderRgb});

/// A style read that is still in flight. The open is what these tests move.
Future<_Style> _styleNever(String language) => Completer<_Style>().future;

Future<_Style> _styleFails(String language) async =>
    throw StateError('no style');

MapArchive _archive({void Function()? onClose}) => MapArchive(
      provider: _NoTiles(),
      close: () async => onClose?.call(),
    );

void main() {
  test('an open that throws is the archive failure, said once', () async {
    var changes = 0;
    final load = MapLoad(
      open: (url) async => throw StateError('no archive'),
      readStyle: _styleNever,
    )..onChanged = () => changes++;

    load.open('https://tiles.example/planet.pmtiles');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(load.shown, MapFailure.archive);
    expect(load.broken, isTrue);
    expect(changes, 1);
    load.close();
  });

  test('an open that never comes back is the same failure, from the bound',
      () async {
    final load = MapLoad(
      open: (url) => Completer<MapArchive>().future,
      readStyle: _styleNever,
      bound: const Duration(milliseconds: 30),
    );

    load.open('https://tiles.example/planet.pmtiles');
    expect(load.shown, isNull, reason: 'nothing has failed yet');
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(load.shown, MapFailure.archive);
    load.close();
  });

  test('an open that lands after the bound takes the notice away', () async {
    // The bound is the only thing between a hanging request and a spinner that
    // never leaves, so it has to fire. What must not happen is the notice
    // staying up over an archive that arrived a moment later.
    final load = MapLoad(
      open: (url) => Future<MapArchive>.delayed(
        const Duration(milliseconds: 80),
        () => _archive(),
      ),
      readStyle: _styleNever,
      bound: const Duration(milliseconds: 20),
    );

    load.open('https://tiles.example/planet.pmtiles');
    await Future<void>.delayed(const Duration(milliseconds: 45));
    expect(load.shown, MapFailure.archive, reason: 'the bound fired first');

    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(load.shown, isNull, reason: 'the map arrived late and is the map');
    load.close();
  });

  test('a retry closes the archive it replaced, and so does a close', () async {
    var closes = 0;
    final load = MapLoad(
      open: (url) async => _archive(onClose: () => closes++),
      readStyle: _styleNever,
    );

    load.open('https://tiles.example/planet.pmtiles');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(closes, 0);

    load.retry('https://tiles.example/planet.pmtiles', 'en');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(closes, 1, reason: 'the archive the retry replaced');

    load.close();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(closes, 2, reason: 'and the one the screen left behind');
  });

  test('a style that throws is the style failure, and a retry says so again',
      () async {
    final load = MapLoad(
      open: (url) async => _archive(),
      readStyle: _styleFails,
    );

    load.open('https://tiles.example/planet.pmtiles');
    load.readStyle('en');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(load.shown, MapFailure.style);
    expect(load.language, isNull, reason: 'a failed read is not a read');

    load.retry('https://tiles.example/planet.pmtiles', 'en');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(load.shown, MapFailure.style, reason: 'it read it again and it failed again');
    load.close();
  });
}
