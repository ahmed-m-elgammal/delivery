import 'package:test/test.dart';
import 'package:vector_map_tiles/src/grid/tile_widgets.dart';
import 'package:vector_map_tiles/src/tile_identity.dart';

void main() {
  test('tiles past the provider maximum zoom collapse to their parent tile',
      () {
    final tiles = <TileIdentity>[
      TileIdentity(16, 4, 6),
      TileIdentity(16, 4, 7),
      TileIdentity(16, 5, 6),
      TileIdentity(16, 5, 7),
      TileIdentity(17, 11, 13),
    ];

    final reduced = TileWidgets.reduceTiles(tiles, 15);

    expect(reduced, {TileIdentity(15, 2, 3)});
  });

  test('tiles within the provider maximum zoom are left unchanged', () {
    final tiles = <TileIdentity>[
      TileIdentity(15, 2, 3),
      TileIdentity(14, 4, 5),
    ];

    expect(TileWidgets.reduceTiles(tiles, 15), tiles.toSet());
  });
}
