import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import '../data/map_endpoints.dart';
import '../domain/location_fix.dart';

const _sourceName = 'protomaps';
const _defaultZoom = 12.0;
// The file ends at zoom 15: the Protomaps basemap itself stops there (the web map
// draws the same file past it by overzooming). In this Flutter layer a zoom past
// 15 asks for the right z15 tile, gets real bytes and paints nothing (emulator
// probe, PR 247), so the map and the pin stop at the file's own last zoom.
const _maxTileZoom = 15;
const _pinZoom = 15.0;
const _maxZoom = 15.0;
// Arish, the launch city (docs/hosting-free-tiers-v1.1.md).
const _defaultCenter = LatLng(31.1316, 33.7984);

/// The map: it draws, and reports taps. Where the pin lives, and what the rest
/// of the screen says, belong to the caller (no text here, so no localization).
/// Loads the PMTiles file named by [MapEndpoints.tilesUrl] and reads only the
/// byte ranges it needs.
class PinMap extends StatefulWidget {
  const PinMap({
    super.key,
    required this.pin,
    required this.onPinChanged,
    required this.unavailable,
    this.tilesUrl = MapEndpoints.tilesUrl,
  });

  final LocationFix? pin;
  final ValueChanged<LocationFix> onPinChanged;

  /// Shown when no map is configured or the file cannot be read.
  final Widget unavailable;
  final String tilesUrl;

  @override
  State<PinMap> createState() => _PinMapState();
}

class _PinMapState extends State<PinMap> {
  final _controller = MapController();
  // the Protomaps daily build uses the v4 layer names; built once, not per frame
  final _theme = ProtomapsThemes.lightV4();
  Future<PmTilesVectorTileProvider>? _provider;

  @override
  void initState() {
    super.initState();
    if (widget.tilesUrl.isNotEmpty) {
      _provider = PmTilesVectorTileProvider.fromSource(widget.tilesUrl);
    }
  }

  @override
  void didUpdateWidget(PinMap old) {
    super.didUpdateWidget(old);
    final pin = widget.pin;
    if (pin != null && pin.isUsable && pin != old.pin) {
      _controller.move(LatLng(pin.latitude, pin.longitude), _pinZoom);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    if (provider == null) return widget.unavailable;
    return FutureBuilder<PmTilesVectorTileProvider>(
      future: provider,
      builder: (context, snapshot) {
        if (snapshot.hasError) return widget.unavailable;
        final tiles = snapshot.data;
        if (tiles == null) {
          return const Center(
            child: SizedBox.square(
              dimension: AppSize.spinner,
              child: CircularProgressIndicator(
                strokeWidth: AppSize.spinnerStroke,
              ),
            ),
          );
        }
        return _map(tiles);
      },
    );
  }

  Widget _map(PmTilesVectorTileProvider tiles) {
    final pin = widget.pin;
    final hasPin = pin != null && pin.isUsable;
    final start = hasPin ? LatLng(pin.latitude, pin.longitude) : _defaultCenter;
    return FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: start,
        initialZoom: hasPin ? _pinZoom : _defaultZoom,
        maxZoom: _maxZoom,
        onTap: (_, point) => widget.onPinChanged(
          LocationFix(latitude: point.latitude, longitude: point.longitude),
        ),
      ),
      children: [
        VectorTileLayer(
          theme: _theme,
          tileProviders: TileProviders({_sourceName: tiles}),
          maximumTileSubstitutionDifference: 2,
          maximumZoom: _maxTileZoom.toDouble(),
        ),
        if (hasPin)
          MarkerLayer(
            markers: [
              Marker(
                point: start,
                width: AppSize.tapTarget,
                height: AppSize.tapTarget,
                alignment: Alignment.topCenter,
                child: const Icon(
                  Icons.location_on,
                  color: AppColors.primary,
                  size: AppSize.tapTarget,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
