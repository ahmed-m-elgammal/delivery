import 'package:flutter/widgets.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../data/map_sprites.dart';

const _sourceName = 'protomaps';

/// The vector tile layer with the worker's POI icons attached when they land.
///
/// The map draws immediately without sprites; when the sheet arrives the layer
/// swaps its sprite style in and the package rebuilds its caches. A retry key
/// on this widget starts the sprite read again too.
class MapVectorTileLayer extends StatefulWidget {
  const MapVectorTileLayer({
    super.key,
    required this.theme,
    required this.source,
    required this.maximumZoom,
  });

  final vtr.Theme theme;
  final VectorTileProvider source;
  final double maximumZoom;

  @override
  State<MapVectorTileLayer> createState() => _MapVectorTileLayerState();
}

class _MapVectorTileLayerState extends State<MapVectorTileLayer> {
  SpriteStyle? _sprites;

  @override
  void initState() {
    super.initState();
    MapSprites.load().then((sprites) {
      if (!mounted || sprites == null) return;
      setState(() => _sprites = sprites);
    }).ignore();
  }

  @override
  Widget build(BuildContext context) {
    return VectorTileLayer(
      theme: widget.theme,
      tileProviders: TileProviders({_sourceName: widget.source}),
      sprites: _sprites,
      maximumTileSubstitutionDifference: 2,
      maximumZoom: widget.maximumZoom,
    );
  }
}
