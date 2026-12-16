import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../../l10n/location_localizations.dart';
import '../data/map_endpoints.dart';
import '../data/map_load.dart';
import '../data/map_theme.dart';
import '../data/map_tile_log.dart';
import '../domain/location_fix.dart';
import '../domain/pin_tap.dart';
import 'map_draw_watch.dart';
import 'map_loading_state.dart';
import 'map_state_surface.dart';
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
/// What the map can put on screen right now.
///
/// It is four states, not a broken flag, because the three that are not [ready]
/// look different to a customer and are drawn differently: a wait says what it
/// is waiting for, a build with no map file says the map is missing, and a map
/// that failed says so and offers the one control that can change it.
enum PinMapStatus {
  /// The archive is opening or the style is being read: nothing to draw yet.
  loading,

  /// The map is drawn.
  ready,

  /// This build has no map file at all. Nothing to retry.
  unavailable,

  /// The map file is configured and could not be drawn.
  failed,
}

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

  /// Called with what the map can draw, and again on every change. The picker
  /// draws its pin over this widget, so it has to know: a pin floating in the
  /// middle of a wait or a failure notice reads as a map that has a point on
  /// it.
  final ValueChanged<PinMapStatus>? onStatus;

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
    // no map file configured: the caller's state, on the map's own surface
    if (opening == null) {
      _reportStatus(PinMapStatus.unavailable);
      return MapStateSurface(child: widget.unavailable);
    }
    final failure = _load.shown;
    if (failure != null) {
      _reportStatus(PinMapStatus.failed);
      return MapStateSurface(child: _failed(context));
    }
    return FutureBuilder<MapArchive>(
      future: opening,
      builder: (context, snapshot) {
        // the error is reported once, from the listener in MapLoad: a failed
        // open is the same notice whether it threw or timed out
        if (snapshot.hasError) {
          _reportStatus(PinMapStatus.failed);
          return MapStateSurface(child: _failed(context));
        }
        final archive = snapshot.data;
        final theme = _load.theme;
        if (archive == null || theme == null) {
          _reportStatus(PinMapStatus.loading);
          MapTileLog.spinner?.call();
          return const MapStateSurface(child: MapLoadingState());
        }
        _reportStatus(PinMapStatus.ready);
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

  /// The map's own failure, in the design system's error state: what happened,
  /// why, and the one control that can change it.
  ///
  /// It deliberately says nothing about the other ways to set a point. Those
  /// belong to whoever is showing the map - the picker's own buttons - and a map
  /// that wrote them into its own notice would be guessing at a screen it does
  /// not own.
  Widget _failed(BuildContext context) {
    final l10n = LocationLocalizations.of(context);
    return AppErrorState(
      message: l10n.mapFailed,
      detail: l10n.mapFailedDetail,
      retryLabel: l10n.mapRetry,
      onRetry: _retry,
    );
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
      creditText: LocationLocalizations.of(context).mapAttribution,
      onMapReady: _onMapReady,
      onTap: _onTap,
      onPositionChanged: _onPositionChanged,
    );
  }
}
