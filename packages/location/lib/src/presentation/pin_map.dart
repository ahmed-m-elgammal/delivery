import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../../l10n/location_localizations.dart';
import '../data/map_endpoints.dart';
import '../data/map_load.dart';
import '../data/map_theme.dart';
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
///
/// What it loads, and whether that failed, is [MapLoad]'s: this widget owns the
/// camera, the pin and the one thing the caller needs to hear, which is whether
/// the map is broken. The two reads are injectable so the failure paths can be
/// tested with an open that throws or hangs, which is the only way those paths
/// are verified by anything but a screenshot.
class PinMap extends StatefulWidget {
  const PinMap({
    super.key,
    required this.pin,
    required this.onPinChanged,
    required this.unavailable,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.onBroken,
    this.openArchive,
    this.readStyle,
    this.openBound = AppDuration.mapOpenBound,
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

  /// How the archive is opened. Null means the real one, which is a network
  /// read of the file's header; a test hands in one that throws or never
  /// returns, because that is the only way those two paths get run.
  final MapArchiveOpen? openArchive;

  /// How the style is read. Null means [MapTheme.loadStyle].
  final MapStyleRead? readStyle;

  /// How long the open is given before it is reported as failed.
  final Duration openBound;

  @override
  State<PinMap> createState() => _PinMapState();
}

class _PinMapState extends State<PinMap> {
  final _controller = MapController();
  late final MapLoad _load = MapLoad(
    open: widget.openArchive ?? MapArchive.open,
    readStyle: widget.readStyle ?? MapTheme.loadStyle,
    bound: widget.openBound,
  );

  /// A camera that has not been built yet throws when it is asked to move, so a
  /// pin that arrives first waits for the map instead of crashing on it.
  bool _mapReady = false;

  /// The centre last handed to the caller, so the map does not report the same
  /// point twice and does not treat its own move as an outside change.
  LocationFix? _reported;

  /// What the caller was last told, so it is told once per change.
  bool? _brokenReported;

  @override
  void initState() {
    super.initState();
    _load.onChanged = _onLoadChanged;
    _load.open(widget.tilesUrl);
  }

  void _onLoadChanged() {
    if (mounted) setState(() {});
  }

  /// Opens the archive and reads the style again, from the failure notice.
  void _retry() {
    _load.retry(widget.tilesUrl, Localizations.localeOf(context).languageCode);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // no map file means the caller's fallback is shown and no style is read
    if (widget.tilesUrl.isEmpty) return;
    _load.readStyle(Localizations.localeOf(context).languageCode);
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
    _load.close();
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
      final first = !_load.feed.userMoved;
      _load.feed.moved();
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

  @override
  Widget build(BuildContext context) {
    final opening = _load.opening;
    if (opening == null) return widget.unavailable;
    final failure = _load.shown;
    _reportBroken(failure != null);
    if (failure != null) return MapLoadFailure.of(context, onRetry: _retry);
    return FutureBuilder<MapArchive>(
      future: opening,
      builder: (context, snapshot) {
        // the error is reported once, from the listener in MapLoad: a failed
        // open is the same notice whether it threw or timed out
        if (snapshot.hasError) return MapLoadFailure.of(context, onRetry: _retry);
        final archive = snapshot.data;
        final theme = _load.theme;
        if (archive == null || theme == null) {
          MapTileLog.spinner?.call();
          return const MapTileLoadingIndicator();
        }
        MapTileLog.mapShown?.call();
        // The draw watch is a bench diagnostic now, not the indicator's signal.
        // It reads the map's own pixels and logs every reading, and it is
        // mounted only when the bench installed a reader, so the app never
        // reads its own pixels and never pays the readback.
        final body = _map(context, archive.provider);
        if (!MapTileLog.probeEnabled || MapTileLog.bandRead == null) return body;
        return MapDrawWatch(
          placeholderRgb: _load.placeholderRgb,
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

  Widget _map(BuildContext context, VectorTileProvider tiles) {
    return PinMapCanvas(
      controller: _controller,
      theme: _load.theme!,
      source: _load.feed.source(tiles),
      feed: _load.feed,
      pin: widget.pin,
      creditText: LocationLocalizations.of(context).mapAttribution,
      onMapReady: _onMapReady,
      onTap: _onTap,
      onPositionChanged: _onPositionChanged,
    );
  }
}
