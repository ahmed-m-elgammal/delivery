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
import '../domain/map_coverage.dart';
import '../domain/pin_tap.dart';
import 'map_draw_watch.dart';
import 'map_ground.dart';
import 'map_loading_state.dart';
import 'map_notice.dart';
import 'map_state_surface.dart';
import 'pin_map_canvas.dart';
import 'pin_map_status.dart';

part 'pin_map_camera.dart';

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
/// camera, the pin and the one thing the caller needs to hear, which is what it
/// can put on screen. The two reads are injectable so the failure paths can be
/// tested with an open that throws or hangs, which is the only way those paths
/// are verified by anything but a screenshot.
class PinMap extends StatefulWidget {
  const PinMap({
    super.key,
    required this.pin,
    required this.centre,
    required this.onPinChanged,
    required this.unavailable,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.onStatus,
    this.onCoverage,
    this.onOutsideTap,
    this.openArchive,
    this.readStyle,
    this.openBound = AppDuration.mapOpenBound,
  });

  /// Where the pin is. The map opens here, and moves here when the caller
  /// changes it (the customer tapped "use my location", or the picker opened on
  /// a saved point).
  final LocationFix? pin;

  /// Where the map opens when there is no pin yet: the point the address
  /// already has, or the position the phone already knows. The caller decides
  /// it, so nothing here names a place; a caller with no point to open on shows
  /// its own empty state instead of building this map.
  final LocationFix centre;

  /// The point under the middle of the map, as the camera moves.
  final ValueChanged<LocationFix> onPinChanged;

  /// Shown when no map file is configured at all. A map file that is
  /// configured and cannot be read is a failure, not this. The caller draws its
  /// own designed state here, on the map's surface, and the map reports itself
  /// broken so a pin is not drawn over a map that is not there.
  final Widget unavailable;
  final String tilesUrl;

  /// Called with the box the archive states, once it is open (and null when
  /// the header states none), so the screen can ask the same question of a
  /// point it holds but the map was not asked to show.
  final ValueChanged<MapCoverage?>? onCoverage;

  /// Called with what the map can draw, and again on every change. The picker
  /// draws its pin over this widget, so it has to know: a pin floating in the
  /// middle of a wait or a failure notice reads as a map that has a point on
  /// it.
  final ValueChanged<PinMapStatus>? onStatus;

  /// Called when a tap lands on ground this build's archive has no tiles for.
  /// The tap is refused - the camera does not move and no point is reported -
  /// and this is how the screen hears that the customer aimed at nothing.
  final VoidCallback? onOutsideTap;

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
  PinMapStatus? _reportedStatus;

  /// The ground the archive holds, as the last build read it.
  MapGround _ground = const MapGround(null);

  /// Whether the last build drew the map. A canvas that was taken away (the
  /// point left the archive, or the map failed) comes back with the camera it
  /// had, because the controller outlives it.
  bool _drawn = false;

  /// Whether the archive's box has been handed to the caller.
  bool _coverageReported = false;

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
    _coverageReported = false;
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
    // a caller with no pin that hands a new centre (the screen moved the map
    // to ground it can draw) moves the camera with it
    if (_mapReady && pin == null && widget.centre != old.centre) {
      _moveTo(widget.centre);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _load.close();
    super.dispose();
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
    final centre = _ground.nearest(
      LocationFix(
        latitude: camera.center.latitude,
        longitude: camera.center.longitude,
      ),
    );
    if (centre == _reported) return;
    _reported = centre;
    widget.onPinChanged(centre);
  }
  @override
  Widget build(BuildContext context) {
    final opening = _load.opening;
    // no map file configured: the caller's state, on the map's own surface
    if (opening == null) {
      _drawn = false;
      _reportStatus(PinMapStatus.unavailable);
      return MapStateSurface(child: widget.unavailable);
    }
    final failure = _load.shown;
    if (failure != null) {
      _drawn = false;
      _reportStatus(PinMapStatus.failed);
      return MapStateSurface(child: MapFailedNotice(onRetry: _retry));
    }
    return FutureBuilder<MapArchive>(
      future: opening,
      builder: (context, snapshot) {
        // the error is reported once, from the listener in MapLoad: a failed
        // open is the same notice whether it threw or timed out
        if (snapshot.hasError) {
          _drawn = false;
          _reportStatus(PinMapStatus.failed);
          return MapStateSurface(child: MapFailedNotice(onRetry: _retry));
        }
        final archive = snapshot.data;
        final theme = _load.theme;
        if (archive == null || theme == null) {
          _drawn = false;
          _reportStatus(PinMapStatus.loading);
          MapTileLog.spinner?.call();
          return const MapStateSurface(child: MapLoadingState());
        }
        // Where the archive's ground ends, read now that the file is open: a
        // point outside it has no map behind it, whatever the connection does.
        _ground = MapGround(archive.coverage);
        _reportCoverage(_ground.coverage);
        // The camera can only open on ground the file holds. Whether the pin
        // is usable is the caller's question, not the map's: the map keeps
        // drawing while it has a place to draw.
        final point = widget.centre;
        if (!_ground.holds(point)) {
          _drawn = false;
          _reportStatus(PinMapStatus.outsideCoverage);
          return const MapStateSurface(child: MapOutsideNotice());
        }
        _reportStatus(PinMapStatus.ready);
        if (!_drawn) {
          _drawn = true;
          _afterMount(point);
        }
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

  /// Tells the caller the box once, after the frame: the caller rebuilds on it,
  /// and a callback during build would have it set state inside ours.
  void _reportCoverage(MapCoverage? coverage) {
    if (_coverageReported) return;
    _coverageReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onCoverage?.call(coverage);
    });
  }

  /// Tells the caller once per change, after the frame: the picker draws the
  /// pin over this widget, and a callback during build would have it set state
  /// inside ours.
  void _reportStatus(PinMapStatus status) {
    if (status == _reportedStatus) return;
    _reportedStatus = status;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onStatus?.call(status);
    });
  }

  Widget _map(BuildContext context, VectorTileProvider tiles) {
    return PinMapCanvas(
      controller: _controller,
      theme: _load.theme!,
      source: _load.feed.source(tiles),
      feed: _load.feed,
      pin: widget.pin,
      centre: widget.centre,
      ground: _ground,
      creditText: LocationLocalizations.of(context).mapAttribution,
      onMapReady: _onMapReady,
      onTap: _onTap,
      onPositionChanged: _onPositionChanged,
    );
  }
}
