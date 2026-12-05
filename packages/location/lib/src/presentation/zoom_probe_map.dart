// ignore_for_file: avoid_print
import 'dart:typed_data';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

/// DIAGNOSTIC, to be deleted with the check build (.github/workflows/map-probe.yml).
/// The same layer setup as PinMap, opened at a fixed zoom, with a provider that
/// prints every tile the layer asks for, so the log says whether a zoom past the
/// file's last zoom is requested as that zoom or as the file's own.
class ZoomProbeMap extends StatefulWidget {
  const ZoomProbeMap({
    super.key,
    required this.tilesUrl,
    required this.zoom,
    this.moveTo = 0,
  });

  final String tilesUrl;
  final double zoom;

  /// When above 0: after 15 s the camera moves to this zoom through the controller, the way PinMap does after a tap.
  final double moveTo;

  @override
  State<ZoomProbeMap> createState() => _ZoomProbeMapState();
}

class _ZoomProbeMapState extends State<ZoomProbeMap> {
  final _theme = ProtomapsThemes.lightV4();
  final _controller = MapController();
  late final Future<PmTilesVectorTileProvider> _provider =
      PmTilesVectorTileProvider.fromSource(widget.tilesUrl);

  @override
  void initState() {
    super.initState();
    if (widget.moveTo > 0) {
      Future<void>.delayed(const Duration(seconds: 15), () {
        print('PROBE move ${widget.zoom} -> ${widget.moveTo}');
        _controller.move(const LatLng(31.1316, 33.7984), widget.moveTo);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PmTilesVectorTileProvider>(
      future: _provider,
      builder: (context, snapshot) {
        final inner = snapshot.data;
        if (inner == null) return const SizedBox.shrink();
        print('PROBE file zoom ${inner.minimumZoom}..${inner.maximumZoom}, map zoom ${widget.zoom}');
        return FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: const LatLng(31.1316, 33.7984),
            initialZoom: widget.zoom,
            maxZoom: 19,
          ),
          children: [
            VectorTileLayer(
              theme: _theme,
              tileProviders: TileProviders({'protomaps': _Logging(inner)}),
              maximumTileSubstitutionDifference: 2,
              maximumZoom: 15,
            ),
          ],
        );
      },
    );
  }
}

class _Logging extends VectorTileProvider {
  _Logging(this.inner);
  final VectorTileProvider inner;

  @override
  Future<Uint8List> provide(TileIdentity tile) async {
    try {
      final bytes = await inner.provide(tile);
      print('PROBE asked z${tile.z} x${tile.x} y${tile.y} -> ${bytes.length} bytes');
      return bytes;
    } catch (error) {
      print('PROBE asked z${tile.z} x${tile.x} y${tile.y} -> FAILED $error');
      rethrow;
    }
  }

  @override
  int get maximumZoom => inner.maximumZoom;
  @override
  int get minimumZoom => inner.minimumZoom;
  @override
  TileOffset get tileOffset => inner.tileOffset;
  @override
  TileProviderType get type => inner.type;
}
