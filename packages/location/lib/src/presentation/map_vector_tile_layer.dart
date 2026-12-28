import 'package:flutter/widgets.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../data/map_sprites.dart';

const _sourceName = 'protomaps';

/// The vector tile layer with the worker's POI icons attached when they land.
///
/// The map draws immediately without sprites; when the sheet arrives the layer
/// starts over with the sheet in place, so the tiles that read it are built
/// with it rather than keeping the empty value they captured. A retry key on
/// this widget starts the sprite read again too.
class MapVectorTileLayer extends StatefulWidget {
  const MapVectorTileLayer({
    super.key,
    required this.theme,
    required this.source,
    required this.maximumZoom,
    this.loadSprites,
  });

  final vtr.Theme theme;
  final VectorTileProvider source;
  final double maximumZoom;

  /// How the sheet is read. Null reads the configured archive's own sheet;
  /// a test hands in its own so the arrival can be timed.
  final Future<SpriteStyle?> Function()? loadSprites;

  @override
  State<MapVectorTileLayer> createState() => _MapVectorTileLayerState();
}

class _MapVectorTileLayerState extends State<MapVectorTileLayer> {
  SpriteStyle? _sprites;

  @override
  void initState() {
    super.initState();
    (widget.loadSprites ?? MapSprites.load)().then((sprites) {
      if (!mounted || sprites == null) return;
      setState(() => _sprites = sprites);
    }).ignore();
  }

  @override
  Widget build(BuildContext context) {
    return VectorTileLayer(
      // The package captures the sheet, and the caches it reads through, when
      // its tile widgets are created; its didUpdateWidget only starts them
      // over when the theme id changes, never when the sprites do. So a sheet
      // set on the existing layer never reached a single tile - the icons were
      // absent and the tiles kept reading the cache that had been disposed
      // underneath them. Keying on the sheet makes the layer a new element the
      // moment one arrives: every tile is then built with the sheet already in
      // place, from caches created with it.
      key: ObjectKey(_sprites),
      theme: widget.theme,
      tileProviders: TileProviders({_sourceName: widget.source}),
      sprites: _sprites,
      maximumTileSubstitutionDifference: 2,
      maximumZoom: widget.maximumZoom,
    );
  }
}
