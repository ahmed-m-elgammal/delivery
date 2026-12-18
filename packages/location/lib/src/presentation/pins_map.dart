import 'package:core/core.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/location_localizations.dart';
import '../data/map_endpoints.dart';
import '../data/map_load.dart';
import '../data/map_theme.dart';
import '../domain/location_fix.dart';
import 'map_loading_state.dart';
import 'map_pins_view.dart';
import 'map_state_surface.dart';

/// The zoom the map opens on when its pins have no area between them.
const _fallbackZoom = 14.0;

/// The archive's own last zoom. A fitted map never asks for a tile the file
/// does not have: past zoom 15 the provider answers nothing and the screen goes
/// blank, which on a map of two places a street apart is the whole map.
const _lastTileZoom = 15.0;

/// A map that shows places instead of choosing one.
///
/// The sibling of [PinMap]: the same archive, style, credit and failure states,
/// but it draws the pins it is given, fits them so they are all on screen at
/// once, and has no centre pin and no tap-to-move. A screen that only has to
/// show where two places are gets the whole load - open, style, the wait, the
/// failure, the retry and the licence - without owning any of it.
///
/// What it deliberately does not do:
/// - no polling and no timer beyond the open's own bound, so a map that is
///   showing two fixed places costs one open and one screen of tiles;
/// - nothing keeps running once it is gone: [MapLoad.close] shuts the archive's
///   HTTP client in [dispose];
/// - no live position of anybody. It draws the points it is handed and never
///   asks for another one.
class PinsMap extends StatefulWidget {
  const PinsMap({
    super.key,
    required this.pins,
    this.unavailable,
    this.uncovered,
    this.failureMessage,
    this.failureDetail,
    this.retryLabel,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.openArchive,
    this.readStyle,
    this.openBound = AppDuration.mapOpenBound,
    this.fitPadding = const EdgeInsets.all(AppSpacing.xl),
    this.fitMinZoom = 12,
    this.fitMaxZoom = _lastTileZoom,
    this.creditBottomInset = 0,
  });

  /// The places to draw. An empty list draws nothing rather than a map of
  /// nowhere.
  final List<MapPin> pins;

  /// What to draw when this build has no map file at all. Null draws nothing,
  /// which is what a screen that only gained a map should do in a build that
  /// ships none.
  final Widget? unavailable;

  /// What to draw when the file has no tiles for one of the pins.
  ///
  /// Null falls back to the failure notice, which is honest but vague: a caller
  /// that can name the loss should pass its own. It is not a failure of the
  /// connection and there is nothing to retry, so it is a state of its own
  /// rather than the error one.
  final Widget? uncovered;

  /// The failure notice's three lines. Null reads them from the location
  /// module's own localization, which is right for a screen in this module and
  /// wrong for a feature that speaks in its own words.
  final String? failureMessage;
  final String? failureDetail;
  final String? retryLabel;

  /// Where the map file lives. The same define the customer side reads, so the
  /// rider and the customer never draw different maps of the same town.
  final String tilesUrl;

  /// How the archive is opened and the style read: null means the real ones, a
  /// test hands in its own so the failure and uncovered paths can run.
  final MapArchiveOpen? openArchive;
  final MapStyleRead? readStyle;

  /// How long the open is given before it is reported as failed.
  final Duration openBound;

  /// Room around the fitted pins for a dot and the words under it.
  final EdgeInsets fitPadding;

  /// A fitted map still has floors and ceilings: 12 is a town, and the ceiling
  /// is the file's last zoom rather than the street corner nobody can see.
  final double fitMinZoom;
  final double fitMaxZoom;

  /// How far to lift the credit off the map's bottom edge, so a panel the
  /// caller draws there cannot cover it. Attribution is a licence condition.
  final double creditBottomInset;

  @override
  State<PinsMap> createState() => _PinsMapState();
}

class _PinsMapState extends State<PinsMap> {
  final _controller = MapController();
  late final MapLoad _load = MapLoad(
    open: widget.openArchive ?? MapArchive.open,
    readStyle: widget.readStyle ?? MapTheme.loadStyle,
    bound: widget.openBound,
  );

  @override
  void initState() {
    super.initState();
    _load.onChanged = _onChanged;
    _load.open(widget.tilesUrl);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // no map file means the caller's state is shown and no style is read
    if (widget.tilesUrl.isEmpty) return;
    _load.readStyle(Localizations.localeOf(context).languageCode);
  }

  @override
  void dispose() {
    _controller.dispose();
    _load.close();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _retry() {
    _load.retry(widget.tilesUrl, Localizations.localeOf(context).languageCode);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pins.isEmpty) return const SizedBox.shrink();
    // no map file in this build: the caller's own state, or nothing at all
    if (widget.tilesUrl.isEmpty || _load.opening == null) {
      return widget.unavailable ?? const SizedBox.shrink();
    }
    if (_load.shown != null) {
      return MapStateSurface(child: _failed(context));
    }
    return FutureBuilder<MapArchive>(
      future: _load.opening,
      builder: (context, snapshot) {
        // the error is reported once, from the listener in MapLoad: a failed
        // open is the same notice whether it threw or timed out
        if (snapshot.hasError) {
          return MapStateSurface(child: _failed(context));
        }
        final archive = snapshot.data;
        final theme = _load.theme;
        if (archive == null || theme == null) {
          return const MapStateSurface(child: MapLoadingState());
        }
        final uncovered = widget.uncovered;
        if (uncovered != null && !_covered(archive)) {
          return MapStateSurface(child: uncovered);
        }
        return MapPinsView(
          controller: _controller,
          theme: theme,
          source: _load.feed.source(archive.provider),
          feed: _load.feed,
          centre: _centre,
          zoom: _fallbackZoom,
          pins: widget.pins,
          creditText: LocationLocalizations.of(context).mapAttribution,
          fitBounds: _bounds,
          fitPadding: widget.fitPadding,
          fitMinZoom: widget.fitMinZoom,
          fitMaxZoom: widget.fitMaxZoom,
          creditBottomInset: widget.creditBottomInset,
        );
      },
    );
  }

  /// Every pin's point, as the area the map opens on. The pins decide the zoom,
  /// so two places a street apart and two places across town both arrive with
  /// both ends visible.
  LatLngBounds get _bounds =>
      LatLngBounds.fromPoints([for (final pin in widget.pins) pin.point]);

  /// The middle of the pins: only the fallback the camera needs, because the
  /// fitted bounds are what the map really opens on.
  LocationFix get _centre {
    var latitude = 0.0;
    var longitude = 0.0;
    for (final pin in widget.pins) {
      latitude += pin.latitude;
      longitude += pin.longitude;
    }
    return LocationFix(
      latitude: latitude / widget.pins.length,
      longitude: longitude / widget.pins.length,
    );
  }

  /// Whether the file has tiles for every pin. An archive whose header carries
  /// no bounds cannot answer, and a map that refuses to draw on a header it
  /// could not read would be worse than one that tries.
  bool _covered(MapArchive archive) {
    final coverage = archive.coverage;
    if (coverage == null) return true;
    return widget.pins.every(
      (pin) => coverage.covers(lat: pin.latitude, lon: pin.longitude),
    );
  }

  Widget _failed(BuildContext context) {
    final l10n = LocationLocalizations.of(context);
    return AppErrorState(
      message: widget.failureMessage ?? l10n.mapFailed,
      detail: widget.failureDetail ?? l10n.mapFailedDetail,
      retryLabel: widget.retryLabel ?? l10n.mapRetry,
      onRetry: _retry,
    );
  }
}
