import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// DIAGNOSTIC, never shipped (.github/workflows/map-probe.yml): the map at one
/// fixed zoom, set by --dart-define=MAP_PROBE_ZOOM, with tile requests logged.
void main() => runApp(
  const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: ZoomProbeMap(
        tilesUrl: MapEndpoints.tilesUrl,
        zoom: 1.0 * int.fromEnvironment('MAP_PROBE_ZOOM', defaultValue: 15),
        moveTo: 1.0 * int.fromEnvironment('MAP_PROBE_MOVE', defaultValue: 0),
      ),
    ),
  ),
);
