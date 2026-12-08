import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../../l10n/location_localizations.dart';
import '../data/map_endpoints.dart';
import '../data/map_first_tile_provider.dart';
import '../data/map_tile_log.dart';
import '../data/map_theme.dart';
import '../domain/launch_city.dart';
import '../domain/location_fix.dart';
import '../domain/pin_tap.dart';
import 'map_credit.dart';
import 'map_draw_watch.dart';
import 'map_first_tile_watch.dart';
import 'map_tile_loading_indicator.dart';

const _sourceName = 'protomaps';
const _defaultZoom = 12.0;
// The file ends at zoom 15: the Protomaps basemap itself stops there (the web map
// draws the same file past it by overzooming). In this Flutter layer a zoom past
// 15 asks for the right z15 tile, gets real bytes and paints nothing (emulator
// probe, PR 247), so the map and the pin stop at the file's own last zoom.
const _maxTileZoom = 15;
const _pinZoom = 15.0;
const _maxZoom = 15.0;

/// Where the credit goes: the page that carries the Open Database License, so
/// the map's own notice is one tap from the licence it names. A link, not
/// user-visible copy, so it is not in the ARB.
const _copyrightUrl = 'https://www.openstreetmap.org/copyright';

/// The map a pin is chosen on.
///
/// The pin is the middle of the map: panning or tapping moves the camera, the
/// camera's centre is reported through [onPinChanged], and the caller draws the
/// pin where it likes (the picker draws it in the middle of the screen). One
/// source of truth, so the pin can never show a point the map is not on, and no
/// marker gesture has to fight the map's own pan.
///
/// It also carries the credit the Open Database License requires, always
/// visible in a corner, one tap from the licence. [unavailable] is shown when
/// no map file is configured or the file cannot be read.
class PinMap extends StatefulWidget {
  const PinMap({
    super.key,
    required this.pin,
    required this.onPinChanged,
    required this.unavailable,
    this.tilesUrl = MapEndpoints.tilesUrl,
  });

  /// Where the pin is. The map opens here, and moves here when the caller
  /// changes it (the customer tapped "use my location", or the picker opened on
  /// a saved point).
  final LocationFix? pin;

  /// The point under the middle of the map, as the camera moves.
  final ValueChanged<LocationFix> onPinChanged;

  /// Shown when no map is configured or the file cannot be read.
  final Widget unavailable;
  final String tilesUrl;

  @override
  State<PinMap> createState() => _PinMapState();
}

class _PinMapState extends State<PinMap> {
  final _controller = MapController();
  /// Our own copy of the v4 light layers, in the app's language. The package's
  /// lightV4() draws no names at all in this renderer (see [MapTheme]), and it
  /// also puts protomaps.github.io glyph and sprite URLs in the style JSON,
  /// which this renderer never fetches: no traffic goes to that host today.
  /// Setting VectorTileLayer.sprites, or moving to a renderer line that honours
  /// those URLs, is what would make it live.
  vtr.Theme? _theme;
  /// The style's own background colour: what the map shows before a tile is
  /// drawn, and the reference the draw watch reads its pixels against.
  int? _placeholderRgb;
  String? _themeLanguage;
  Future<PmTilesVectorTileProvider>? _provider;

  /// How many tile requests the map has made that have not come back yet, and
  /// whether any tile's bytes have arrived. The spinner above waits while the
  /// first is above zero and the second is false: a fetch really outstanding,
  /// with nothing drawn yet.
  ///
  /// The count, not "the first outcome", because the first screen goes out as
  /// eight requests in one frame. Settling on whichever of the eight finished
  /// first would take the spinner down when one of them failed while the other
  /// seven were still coming.
  int _tileOutstanding = 0;
  bool _tileArrived = false;

  /// The provider the layer is handed, built once per archive.
  ///
  /// A fresh [FirstTileProvider] on every build would start its count at zero
  /// while the requests already in flight belong to the previous one, so the
  /// spinner would be reading a count of some other set of fetches than the
  /// map's.
  PmTilesVectorTileProvider? _sourceFor;
  VectorTileProvider? _source;

  VectorTileProvider _tileSource(PmTilesVectorTileProvider tiles) {
    if (!identical(tiles, _sourceFor)) {
      _sourceFor = tiles;
      // A different archive is a different set of fetches: the old counts say
      // nothing about it.
      _tileOutstanding = 0;
      _tileArrived = false;
      _source = MapTileLog.wrap(
        FirstTileProvider(tiles, onChanged: _onTileStateChanged),
      );
    }
    return _source!;
  }

  /// A camera that has not been built yet throws when it is asked to move, so a
  /// pin that arrives first waits for the map instead of crashing on it.
  bool _mapReady = false;

  /// The centre last handed to the caller, so the map does not report the same
  /// point twice and does not treat its own move as an outside change.
  LocationFix? _reported;

  @override
  void initState() {
    super.initState();
    if (widget.tilesUrl.isNotEmpty) {
      _provider = PmTilesVectorTileProvider.fromSource(widget.tilesUrl);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // no map file means the caller's fallback is shown and no style is read
    if (widget.tilesUrl.isEmpty) return;
    final language = Localizations.localeOf(context).languageCode;
    if (language == _themeLanguage) return;
    // the language is remembered only once its style is in hand: remembering it
    // here would make a failed read look like a finished one, and the map would
    // keep the spinner (or the previous language) for good
    MapTheme.loadStyle(language).then((style) {
      if (!mounted) return;
      setState(() {
        _theme = style.theme;
        _placeholderRgb = style.placeholderRgb;
        _themeLanguage = language;
      });
    }, onError: (Object _) {
      if (mounted) setState(() => _themeLanguage = null);
    }).ignore();
  }

  @override
  void didUpdateWidget(PinMap old) {
    super.didUpdateWidget(old);
    final pin = widget.pin;
    // a point the caller chose (use my location, or the saved pin the picker
    // opened with) moves the map; a point the map itself reported does not
    if (_mapReady && pin != null && pin.isUsable && pin != old.pin && pin != _reported) {
      _moveTo(pin);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    // The archive behind the provider opened its own HTTP client
    // (`PmTilesArchive.from` with closeClient: true) and nothing else closes
    // it: leaving it open leaks the client on every visit to the screen.
    final provider = _provider;
    if (provider != null) {
      provider
          .then((tiles) => tiles.archive.close(), onError: (Object _) {})
          .ignore();
    }
    super.dispose();
  }

  void _moveTo(LocationFix point) {
    final zoom = _mapReady ? _controller.camera.zoom : _pinZoom;
    _controller.move(LatLng(point.latitude, point.longitude), zoom);
  }

  void _onMapReady() {
    _mapReady = true;
  }

  /// Tapping the map brings that point to the middle, which is where the pin is.
  ///
  /// The point is reported here rather than left to [onPositionChanged], because
  /// a tap that lands on the pin itself resolves to the centre the map is
  /// already on: the camera does not move, no position change fires, and the
  /// first tap a customer makes, on the pin, would do nothing at all. A real
  /// move reports the same point again, which the guard below swallows.
  void _onTap(TapPosition _, LatLng point) {
    if (!_mapReady) return;
    final target = LocationFix(
      latitude: point.latitude,
      longitude: point.longitude,
    );
    _moveTo(target);
    if (!tapReportsPoint(target, _reported)) return;
    _reported = target;
    widget.onPinChanged(target);
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    // Logged before the guard below: the guard drops repeats, and a camera that
    // has settled is exactly what has to be distinguishable from one still
    // moving.
    MapTileLog.camera?.call(
      camera.center.latitude,
      camera.center.longitude,
      camera.zoom,
      hasGesture,
    );
    final centre = LocationFix(
      latitude: camera.center.latitude,
      longitude: camera.center.longitude,
    );
    if (centre == _reported) return;
    _reported = centre;
    widget.onPinChanged(centre);
  }

  /// The credit is the licence's door: tapping it opens the ODbL page. A phone
  /// that cannot open a browser keeps the credit on the map, which is the part
  /// the licence asks for.
  Future<void> _openCopyright() async {
    try {
      await launchUrl(
        Uri.parse(_copyrightUrl),
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      // no browser, or no platform behind the launcher: nothing to say here
    }
  }

  /// A tile request went out, came back, or failed: the count moved, and that
  /// is the only thing the spinner waits on. A failed fetch is not an arrival,
  /// so it moves the count and leaves the arrival flag alone.
  void _onTileStateChanged(int outstanding, bool arrived) {
    if (!mounted) return;
    if (outstanding == _tileOutstanding && arrived == _tileArrived) return;
    setState(() {
      _tileOutstanding = outstanding;
      _tileArrived = arrived;
    });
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
          MapTileLog.spinner?.call();
          return const MapTileLoadingIndicator();
        }
        if (_theme == null) {
          MapTileLog.spinner?.call();
          return const MapTileLoadingIndicator();
        }
        MapTileLog.mapShown?.call();
        // The draw watch is a bench diagnostic now, not the indicator's signal.
        // It reads the map's own pixels and logs every reading, and it is
        // mounted only when the bench installed a reader, so the app never
        // reads its own pixels and never pays the readback.
        final body = _map(context, tiles);
        if (!MapTileLog.probeEnabled || MapTileLog.bandRead == null) return body;
        return MapDrawWatch(
          placeholderRgb: _placeholderRgb,
          onDrawn: () {},
          child: body,
        );
      },
    );
  }

  Widget _map(BuildContext context, PmTilesVectorTileProvider tiles) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_lastSize != constraints.biggest) {
          _lastSize = constraints.biggest;
          MapTileLog.mapSize?.call(
            constraints.maxWidth,
            constraints.maxHeight,
          );
        }
        return _mapBody(context, tiles);
      },
    );
  }

  Size? _lastSize;

  Widget _mapBody(BuildContext context, PmTilesVectorTileProvider tiles) {
    final l10n = LocationLocalizations.of(context);
    final pin = widget.pin;
    final start = (pin != null && pin.isUsable) ? pin : launchCity;
    return FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: LatLng(start.latitude, start.longitude),
        initialZoom: pin == null ? _defaultZoom : _pinZoom,
        maxZoom: _maxZoom,
        // a pin chosen on a map does not need the map turned under it
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: _onMapReady,
        onTap: _onTap,
        onPositionChanged: _onPositionChanged,
      ),
      children: [
        VectorTileLayer(
          theme: _theme!,
          // the provider itself unless the map bench has installed a tap; the
          // first-tile watch is what keeps the loading indicator up until
          // something is actually drawn
          tileProviders: TileProviders({
            _sourceName: _tileSource(tiles),
          }),
          maximumTileSubstitutionDifference: 2,
          maximumZoom: _maxTileZoom.toDouble(),
        ),
        // The spinner above goes the moment the archive and the style are
        // ready, which on a slow link is before a single tile has been drawn:
        // the user then sees the grid, the pin and the credit with nothing
        // saying more is coming. This keeps an indicator up until the first
        // tile arrives, and then it is gone for good.
        MapFirstTileWatch(
          outstanding: _tileOutstanding,
          arrived: _tileArrived,
        ),
        // ODbL: the credit is always on the map, small, and the licence is one
        // tap away. It is not behind a toggle and it does not move off-screen.
        // A margin inside the map's own edge, so the box is not flush against
        // the screen and the last word cannot be clipped by the frame.
        MapCredit(text: l10n.mapAttribution, onOpen: _openCopyright),
      ],
    );
  }
}
