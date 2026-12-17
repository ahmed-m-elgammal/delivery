import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../data/map_tile_feed.dart';
import '../data/map_tile_log.dart';
import '../domain/location_fix.dart';
import 'map_credit.dart';
import 'map_first_tile_watch.dart';

const _sourceName = 'protomaps';

/// Where the credit goes: the page that carries the Open Database License, so
/// the map's own notice is one tap from the licence it names. A link, not
/// user-visible copy, so it is not in the ARB.
const _copyrightUrl = 'https://www.openstreetmap.org/copyright';
const _defaultZoom = 12.0;
// The archive ends at zoom 15: the Protomaps basemap itself stops there, and
// the web map draws the same file past it by overzooming. Here a zoom past 15
// asks the provider for the tile at the camera's zoom - z16, z17 - the archive
// has no such tile, the provider answers TileNotFound, and nothing paints
// (emulator probe, PR 247). So the map and the pin stop at the file's last zoom.
//
// Two corrections to what this comment used to say, established on 17 Dec 2026
// by reading vector_map_tiles 9.0.0-beta.9 rather than the probe's log:
// - it does not ask for "the right z15 tile". It asks for z16 and gets nothing.
//   The overzoom path that would draw a fragment of the last tile exists in the
//   package (SlippyMapTranslator, GridTileSizer) and never runs, because
//   tile_widgets.dart `_reduce` picks `tile.z` in both arms of its conditional.
// - the `maximumZoom` passed to VectorTileLayer below does nothing in vector
//   mode: it is read only by raster mode and by hasRenderDifferences. The
//   archive's own maxzoom is what really holds this map at 15.
// Lifting the cap therefore means forking or vendoring a discontinued package;
// that was considered on 17 Dec and deliberately not done.
const _maxTileZoom = 15;
const _pinZoom = 15.0;
const _maxZoom = 15.0;

/// The map itself: the vector layer, the first-tile indicator and the credit.
///
/// Split out of [PinMap] so the widget that owns the archive, the style and the
/// failure state stays readable and under the file cap. Everything it needs is
/// handed in: it starts nothing and decides nothing about the load.
class PinMapCanvas extends StatefulWidget {
  const PinMapCanvas({
    super.key,
    required this.controller,
    required this.theme,
    required this.source,
    required this.feed,
    required this.pin,
    required this.centre,
    required this.creditText,
    required this.onMapReady,
    required this.onTap,
    required this.onPositionChanged,
  });

  final MapController controller;
  final vtr.Theme theme;

  /// The provider the layer draws from, already wrapped for the feed.
  final VectorTileProvider source;
  final MapTileFeed feed;
  final LocationFix? pin;

  /// Where the map opens when there is no pin: the address's own point, or the
  /// position the phone already knows. A caller with neither does not build
  /// this widget, so the map is never opened on a place nobody chose.
  final LocationFix centre;
  final String creditText;
  final VoidCallback onMapReady;
  final void Function(TapPosition tap, LatLng point) onTap;
  final void Function(MapCamera camera, bool hasGesture) onPositionChanged;

  @override
  State<PinMapCanvas> createState() => _PinMapCanvasState();
}

class _PinMapCanvasState extends State<PinMapCanvas> {
  Size? _lastSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_lastSize != constraints.biggest) {
          _lastSize = constraints.biggest;
          MapTileLog.mapSize?.call(
            constraints.maxWidth,
            constraints.maxHeight,
          );
        }
        return _canvas();
      },
    );
  }

  /// The credit is the licence's door: tapping it opens the ODbL page. A phone
  /// that cannot open a browser keeps the credit on the map, which is the part
  /// the licence asks for.
  Future<void> _openCredit() async {
    try {
      await launchUrl(
        Uri.parse(_copyrightUrl),
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      // no browser, or no platform behind the launcher: nothing to say here
    }
  }

  Widget _canvas() {
    final pin = widget.pin;
    final start = (pin != null && pin.isUsable) ? pin : widget.centre;
    return FlutterMap(
      mapController: widget.controller,
      options: MapOptions(
        initialCenter: LatLng(start.latitude, start.longitude),
        initialZoom: pin == null ? _defaultZoom : _pinZoom,
        maxZoom: _maxZoom,
        // a pin chosen on a map does not need the map turned under it
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: widget.onMapReady,
        onTap: widget.onTap,
        onPositionChanged: widget.onPositionChanged,
      ),
      children: [
        VectorTileLayer(
          // A retry rebuilds the layer from scratch, so the package asks for
          // the first screen again instead of serving the failure it cached.
          key: ValueKey<int>(widget.feed.attempt),
          theme: widget.theme,
          // the provider itself unless the map bench has installed a tap; the
          // first-tile watch is what keeps the loading indicator up until
          // something is actually drawn
          tileProviders: TileProviders({_sourceName: widget.source}),
          maximumTileSubstitutionDifference: 2,
          maximumZoom: _maxTileZoom.toDouble(),
        ),
        // The spinner above goes the moment the archive and the style are
        // ready, which on a slow link is before a single tile has been drawn:
        // the user then sees the grid, the pin and the credit with nothing
        // saying more is coming. This keeps an indicator up until the first
        // tile arrives, and then it is gone for good.
        MapFirstTileWatch(
          outstanding: widget.feed.outstanding,
          arrived: widget.feed.arrived,
          userMoved: widget.feed.userMoved,
        ),
        // ODbL: the credit is always on the map, small, and the licence is one
        // tap away. It is not behind a toggle and it does not move off-screen.
        // A margin inside the map's own edge, so the box is not flush against
        // the screen and the last word cannot be clipped by the frame.
        MapCredit(text: widget.creditText, onOpen: _openCredit),
      ],
    );
  }
}
