import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../../l10n/location_localizations.dart';
import '../data/map_endpoints.dart';
import '../data/map_theme.dart';
import '../domain/launch_city.dart';
import '../domain/location_fix.dart';
import '../domain/pin_tap.dart';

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
  String? _themeLanguage;
  Future<PmTilesVectorTileProvider>? _provider;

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
    MapTheme.load(language)
        .then(
          (theme) {
            if (!mounted) return;
            setState(() {
              _theme = theme;
              _themeLanguage = language;
            });
          },
          onError: (Object _) {
            if (mounted) setState(() => _themeLanguage = null);
          },
        )
        .ignore();
  }

  @override
  void didUpdateWidget(PinMap old) {
    super.didUpdateWidget(old);
    final pin = widget.pin;
    // a point the caller chose (use my location, or the saved pin the picker
    // opened with) moves the map; a point the map itself reported does not
    if (_mapReady &&
        pin != null &&
        pin.isUsable &&
        pin != old.pin &&
        pin != _reported) {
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
        if (_theme == null) {
          return const Center(
            child: SizedBox.square(
              dimension: AppSize.spinner,
              child: CircularProgressIndicator(
                strokeWidth: AppSize.spinnerStroke,
              ),
            ),
          );
        }
        return _map(context, tiles);
      },
    );
  }

  Widget _map(BuildContext context, PmTilesVectorTileProvider tiles) {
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
          tileProviders: TileProviders({_sourceName: tiles}),
          maximumTileSubstitutionDifference: 2,
          maximumZoom: _maxTileZoom.toDouble(),
          // The layer's own parsed-tile cache holds 20 entries by default, and
          // one screen plus a pan plus the substituted zooms walks past that:
          // the tile that falls out is fetched again the next time the view
          // comes back to it, seconds later, at one round trip each. 200 keeps
          // a whole session's worth of a 412x915 screen without touching what
          // is drawn or how it is fetched.
          memoryTileDataCacheMaxSize: 200,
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

/// The Open Database License credit.
///
/// It owns its tap recognizer rather than leaning on
/// SimpleAttributionLayer.singleLink, which allocates one inside its builder and
/// never disposes it: a recognizer leaked per rebuild was survivable while the
/// credit was a backup path, and is not now that it is the only way the credit
/// opens. Nothing may wrap this in a tap detector either, because the layer
/// fills the map and a detector around it swallows every tap on the map.
class MapCredit extends StatefulWidget {
  const MapCredit({required this.text, required this.onOpen, super.key});

  final String text;
  final VoidCallback onOpen;

  @override
  State<MapCredit> createState() => _MapCreditState();
}

class _MapCreditState extends State<MapCredit> {
  late final TapGestureRecognizer _tap;

  @override
  void initState() {
    super.initState();
    _tap = TapGestureRecognizer()..onTap = widget.onOpen;
  }

  @override
  void didUpdateWidget(MapCredit old) {
    super.didUpdateWidget(old);
    if (old.onOpen != widget.onOpen) _tap.onTap = widget.onOpen;
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: AppColors.textPrimary);
    return Align(
      alignment: Alignment.bottomRight,
      // a margin inside the map's own edge, so the box is not flush against the
      // frame and the last word cannot be clipped by it
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.xs),
        padding: const EdgeInsets.all(AppSpacing.xs),
        color: AppColors.surface,
        child: Text.rich(
          TextSpan(text: widget.text, style: style, recognizer: _tap),
        ),
      ),
    );
  }
}
