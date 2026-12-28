import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import '../data/map_tile_feed.dart';
import '../domain/location_fix.dart';
import '../domain/pin_hit.dart';
import 'map_credit.dart';
import 'map_first_tile_watch.dart';
import 'map_vector_tile_layer.dart';

/// The archive's own last zoom. Past it the vendored vector_map_tiles copy
/// asks the provider for z15 tiles and scales them (see pin_map_canvas.dart).
const _maxTileZoom = 15;

/// The camera ceiling: the tile layer overzooms so zooming in stays useful.
const _maxZoom = 18.0;

/// One point drawn on the map, with the widget that marks it.
///
/// The marker is a widget rather than a picture so the caller owns how a pin
/// looks - a shop, a rider, a chosen address - and this layer only says where
/// it goes.
class MapPin {
  const MapPin({
    required this.id,
    required this.latitude,
    required this.longitude,
    this.child,
    this.width = 44,
    this.height = 44,
  });

  final String id;
  final double latitude;
  final double longitude;

  /// What marks the point. Null when the view builds each marker itself from
  /// [MapPinsView.pinBuilder], which is how a caller shows or hides part of a
  /// pin without rebuilding the whole map.
  final Widget? child;
  final double width;
  final double height;

  LatLng get point => LatLng(latitude, longitude);
}

/// A map that shows points instead of choosing one.
///
/// The sibling of [PinMapCanvas]: the same archive, the same style, the same
/// first-tile watch and credit, but no centre pin and no tap-to-move. It draws
/// whatever [pins] it is given and reports a tap on one, so a screen that shows
/// many places does not have to reimplement the map's loading or its licence.
class MapPinsView extends StatelessWidget {
  const MapPinsView({
    super.key,
    required this.controller,
    required this.theme,
    required this.source,
    required this.feed,
    required this.centre,
    required this.zoom,
    required this.pins,
    required this.creditText,
    this.onCreditTap,
    this.onPinTap,
    this.onMapReady,
    this.onPositionChanged,
    this.pinBuilder,
    this.labelled,
    this.fitBounds,
    this.fitPadding = const EdgeInsets.all(48),
    this.fitMinZoom = 12,
    this.fitMaxZoom = 17,
    this.creditBottomInset = 0,
  });

  final MapController controller;
  final vtr.Theme theme;
  final VectorTileProvider source;
  final MapTileFeed feed;
  final LocationFix centre;
  final double zoom;
  final List<MapPin> pins;
  final String creditText;

  /// Tapping the credit opens the licence page. Null opens the ODbL page this
  /// widget already names, which is what every caller wants.
  final VoidCallback? onCreditTap;
  final void Function(String id)? onPinTap;
  final VoidCallback? onMapReady;
  final void Function(MapCamera camera, bool hasGesture)? onPositionChanged;

  /// Builds a pin's widget, told whether its label may draw. Given the camera,
  /// so a caller that has to fit labels together can use the live projection.
  final Widget Function(MapPin pin, bool labelled)? pinBuilder;

  /// The area the map opens on, when it is known: every pin, with padding, at
  /// whatever zoom holds them.
  ///
  /// A fixed opening zoom was wrong for a map whose job is showing the shops
  /// near you: four shops in a town centre drew on top of each other, two of
  /// them as one pin, and their names reached into the shop below. Fitting the
  /// pins opens at the zoom that holds them and lets the names sit apart.
  final LatLngBounds? fitBounds;

  /// Room left around [fitBounds] for a pin's dot and the name under it.
  final EdgeInsets fitPadding;

  /// A fitted map still has floors and ceilings: 12 is a town, 17 is a street
  /// corner, and neither is useful outside that.
  final double fitMinZoom;
  final double fitMaxZoom;

  /// Which pins may show their label, given the camera as it is now. Called on
  /// every camera change, because whether two labels collide depends on where
  /// the map is, not only on how far in it is.
  final Set<String> Function(MapCamera camera)? labelled;

  /// How far to lift the credit off the bottom edge, so a panel the caller draws
  /// there cannot cover it. Attribution has to stay visible: it is a licence
  /// condition, not a layout preference.
  final double creditBottomInset;

  Future<void> _openLicence() async {
    try {
      await launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      // no browser behind the launcher: the credit itself stays on the map,
      // which is the part the licence asks for
    }
  }

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: LatLng(centre.latitude, centre.longitude),
        initialZoom: zoom,
        initialCameraFit: fitBounds == null
            ? null
            : CameraFit.bounds(
                bounds: fitBounds!,
                padding: fitPadding,
                minZoom: fitMinZoom,
                maxZoom: fitMaxZoom,
              ),
        // The tap is resolved against the pins' own points, not against what
        // is painted under the finger: a marker's box used to take the tap
        // across its whole width, so a tap on one shop opened a neighbour.
        onTap: onPinTap == null
            ? null
            : pinTapHandler(
                pins: pins,
                controller: controller,
                onPinTap: onPinTap!,
              ),
        maxZoom: _maxZoom,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: onMapReady,
        onPositionChanged: onPositionChanged,
      ),
      children: [
        MapVectorTileLayer(
          // a retry rebuilds the layer from scratch, so the package asks for
          // the first screen again instead of serving the failure it cached
          key: ValueKey<int>(feed.attempt),
          theme: theme,
          source: source,
          maximumZoom: _maxTileZoom.toDouble(),
        ),
        MapPinsLayer(pins: pins, builder: pinBuilder, labelled: labelled),
        MapFirstTileWatch(
          outstanding: feed.outstanding,
          arrived: feed.arrived,
          userMoved: feed.userMoved,
        ),
        // ODbL: the credit stays on the map, small, and the licence is one tap
        // away, exactly as on the picker
        MapCredit(
          text: creditText,
          onOpen: onCreditTap ?? _openLicence,
          bottomInset: creditBottomInset,
        ),
      ],
    );
  }
}

/// The pins, rebuilt whenever the camera moves.
///
/// It reads the camera from the map rather than from its owner, so a screen
/// that has to fit labels together gets the projection it needs without
/// rebuilding the whole map on every pan.
class MapPinsLayer extends StatelessWidget {
  const MapPinsLayer({
    super.key,
    required this.pins,
    this.builder,
    this.labelled,
  });

  final List<MapPin> pins;
  final Widget Function(MapPin pin, bool labelled)? builder;
  final Set<String> Function(MapCamera camera)? labelled;

  /// How far outside the viewport a pin still draws, in logical pixels: a
  /// marker and the name under it straddle the pin's point, so a pin whose
  /// point is just off screen still has pixels on it.
  static const cullMargin = 96.0;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final shown = labelled?.call(camera);
    return MarkerLayer(
      markers: [
        for (final pin in pins)
          if (_canPaint(camera, pin))
          Marker(
            key: ValueKey<String>(pin.id),
            point: pin.point,
            width: pin.width,
            height: pin.height,
            // the marker draws; the map's own tap decides which pin was hit.
            // A detector here would claim the tap over the marker's whole box,
            // which is what opened the wrong shop.
            child: IgnorePointer(
              child: builder == null
                  ? pin.child ?? const SizedBox.shrink()
                  : builder!(pin, shown?.contains(pin.id) ?? true),
            ),
          ),
      ],
    );
  }
}

extension on MapPinsLayer {
  /// Whether the pin can paint anything inside the viewport.
  ///
  /// Every marker used to be built and positioned on every camera frame, so
  /// the cost followed how many shops the map had rather than how many were
  /// on screen: 16 pins were fine, 300-500 dropped it to 20-30 fps. The
  /// bounds are grown by [MapPinsLayer.cullMargin] so a pin arriving at an
  /// edge is drawn before its first pixel would show, rather than popping in
  /// and out as the map moves.
  bool _canPaint(MapCamera camera, MapPin pin) {
    final visible = camera.visibleBounds;
    final size = camera.size;
    if (size.width <= 0 || size.height <= 0) return true;
    final latPad = (visible.north - visible.south) * (MapPinsLayer.cullMargin / size.height);
    final lonPad = (visible.east - visible.west) * (MapPinsLayer.cullMargin / size.width);
    return pin.latitude >= visible.south - latPad &&
        pin.latitude <= visible.north + latPad &&
        pin.longitude >= visible.west - lonPad &&
        pin.longitude <= visible.east + lonPad;
  }
}

/// The map's own tap, resolved to the pin under the finger.
///
/// Here rather than inside the widget so the rule can be exercised against a
/// real map without a tile source: what the test drives is what the screen
/// runs.
TapCallback pinTapHandler({
  required List<MapPin> pins,
  required MapController controller,
  required void Function(String id) onPinTap,
  double radius = 26,
}) {
  return (tap, _) {
    final at = tap.relative;
    if (at == null) return;
    final camera = controller.camera;
    final id = pinAtTap(
      pins: [
        for (final pin in pins)
          TappablePin(id: pin.id, at: camera.latLngToScreenOffset(pin.point)),
      ],
      tap: at,
      radius: radius,
    );
    if (id != null) onPinTap(id);
  };
}
