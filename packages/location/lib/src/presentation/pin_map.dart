import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../../l10n/location_localizations.dart';
import '../data/map_endpoints.dart';
import '../data/map_startup.dart';
import '../data/map_theme.dart';
import '../data/map_tile_feed.dart';
import '../data/map_tile_log.dart';
import '../domain/location_fix.dart';
import '../domain/pin_tap.dart';
import 'map_draw_watch.dart';
import 'map_load_failure.dart';
import 'map_tile_loading_indicator.dart';
import 'pin_map_canvas.dart';

const _pinZoom = 15.0;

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
/// no map file is configured at all.
class PinMap extends StatefulWidget {
  const PinMap({
    super.key,
    required this.pin,
    required this.onPinChanged,
    required this.unavailable,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.onBroken,
  });

  /// Where the pin is. The map opens here, and moves here when the caller
  /// changes it (the customer tapped "use my location", or the picker opened on
  /// a saved point).
  final LocationFix? pin;

  /// The point under the middle of the map, as the camera moves.
  final ValueChanged<LocationFix> onPinChanged;

  /// Shown when no map file is configured at all. A map file that is
  /// configured and cannot be read is a failure, not this.
  final Widget unavailable;
  final String tilesUrl;

  /// Called when the map cannot be drawn, and again when it can. The picker
  /// draws its pin over this widget, so it has to know: a pin floating in the
  /// middle of a failure notice reads as the map having a point on it.
  final ValueChanged<bool>? onBroken;

  @override
  State<PinMap> createState() => _PinMapState();
}

class _PinMapState extends State<PinMap> {
  final _controller = MapController();
  /// Our own copy of the v4 light layers, in the app's language. The package's
  /// lightV4() draws no names at all in this renderer (see [MapTheme]), and it
  /// also puts protomaps.github.io glyph and sprite URLs in the style JSON,
  /// which this renderer never fetches: no traffic goes to that host today.
  vtr.Theme? _theme;
  /// The style's own background colour: what the map shows before a tile is
  /// drawn, and the reference the draw watch reads its pixels against.
  int? _placeholderRgb;
  String? _themeLanguage;
  Future<PmTilesVectorTileProvider>? _provider;

  /// Requests in flight, whether any tile arrived, and whether the user has
  /// moved the map.
  final _feed = MapTileFeed();

  /// A camera that has not been built yet throws when it is asked to move, so a
  /// pin that arrives first waits for the map instead of crashing on it.
  bool _mapReady = false;

  /// The centre last handed to the caller, so the map does not report the same
  /// point twice and does not treat its own move as an outside change.
  LocationFix? _reported;

  /// Why the map cannot be drawn, if it cannot, and the bound on the open.
  ///
  /// Four paths used to end differently and none of them said anything: an
  /// archive that threw drew the caller's wireframe placeholder, an archive
  /// that never came back spun for the life of the screen, a style read that
  /// failed spun for the life of the screen too, and a first screen whose tiles
  /// all failed left an empty map with a pin on it. They are one state here
  /// because they are one fact to a customer.
  MapFailure? _failure;
  Timer? _openBound;

  /// What the caller was last told, so it is told once per change.
  bool? _brokenReported;

  @override
  void initState() {
    super.initState();
    _feed.onChanged = _onTileStateChanged;
    if (widget.tilesUrl.isNotEmpty) _open();
  }

  /// Opens the archive, with a bound on it.
  ///
  /// The open is a network read, and a network read can hang: nothing else on
  /// this screen timed it, so a request that never came back spun forever. The
  /// bound is what turns that into the same notice a failed open gets.
  void _open() {
    // Marked, so the bench can say what the archive open cost on its own
    // instead of reading it out of the window that also holds the first frame
    // and the style read.
    final opening = MapStartup.track(
      'archive',
      PmTilesVectorTileProvider.fromSource(widget.tilesUrl),
    );
    _provider = opening;
    _openBound?.cancel();
    _openBound = Timer(AppDuration.mapOpenBound, () {
      if (!mounted) return;
      setState(() => _failure = MapFailure.archive);
    });
    opening.then((_) {
      _openBound?.cancel();
    }, onError: (Object _) {
      _openBound?.cancel();
      if (mounted) setState(() => _failure = MapFailure.archive);
    }).ignore();
  }

  /// Reads the style for [language], and says so when it cannot.
  void _loadStyle(String language) {
    MapStartup.track('style', MapTheme.loadStyle(language)).then((style) {
      if (!mounted) return;
      setState(() {
        _theme = style.theme;
        _placeholderRgb = style.placeholderRgb;
        _themeLanguage = language;
      });
    }, onError: (Object _) {
      if (!mounted) return;
      setState(() {
        _themeLanguage = null;
        _failure = MapFailure.style;
      });
    }).ignore();
  }

  /// Opens the archive and reads the style again, from the failure notice.
  ///
  /// Both, not one: the notice does not say which of them failed, and a retry
  /// that re-read only the one that did would leave the other stale. The tile
  /// feed starts from zero so the spinner and the notice are decided on the new
  /// attempt rather than on the old one's counts.
  void _retry() {
    if (widget.tilesUrl.isEmpty) return;
    final language = Localizations.localeOf(context).languageCode;
    setState(() {
      _failure = null;
      _theme = null;
      _themeLanguage = null;
      _feed.reset();
      _open();
    });
    _loadStyle(language);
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
    _loadStyle(language);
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
    _openBound?.cancel();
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
    // A warm open never reaches the provider, so nothing arrives: without this
    // the first pan flashes the spinner over a drawn map for one round trip.
    if (hasGesture) {
      final first = !_feed.userMoved;
      _feed.moved();
      if (first) setState(() {});
    }
    final centre = LocationFix(
      latitude: camera.center.latitude,
      longitude: camera.center.longitude,
    );
    if (centre == _reported) return;
    _reported = centre;
    widget.onPinChanged(centre);
  }

  /// A request went out, came back, or failed: the count moved, which is the only
  /// thing the spinner waits on. A failure moves the count and not the flag.
  void _onTileStateChanged(int outstanding, bool arrived) {
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    if (provider == null) return widget.unavailable;
    final failed = _failure ?? (_feed.tilesFailed ? MapFailure.tiles : null);
    _reportBroken(failed != null);
    if (failed != null) return MapLoadFailure.of(context, onRetry: _retry);
    return FutureBuilder<PmTilesVectorTileProvider>(
      future: provider,
      builder: (context, snapshot) {
        // the error is reported once, from the listener in [_open]: a failed
        // open is the same notice whether it threw or timed out
        if (snapshot.hasError) return MapLoadFailure.of(context, onRetry: _retry);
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

  /// Tells the caller once per change, after the frame: the picker draws the
  /// pin over this widget, and a callback during build would have it set state
  /// inside ours.
  void _reportBroken(bool broken) {
    if (broken == _brokenReported) return;
    _brokenReported = broken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onBroken?.call(broken);
    });
  }

  Widget _map(BuildContext context, PmTilesVectorTileProvider tiles) {
    return PinMapCanvas(
      controller: _controller,
      theme: _theme!,
      source: _feed.source(tiles),
      feed: _feed,
      pin: widget.pin,
      creditText: LocationLocalizations.of(context).mapAttribution,
      onMapReady: _onMapReady,
      onTap: _onTap,
      onPositionChanged: _onPositionChanged,
    );
  }
}

/// The ways the map can fail to appear, as one state the screen can say.
///
/// [archive] is the open throwing or not coming back inside its bound;
/// [style] is the style read failing; [tiles] is a first screen whose every
/// request settled with nothing drawn.
enum MapFailure { archive, style, tiles }
