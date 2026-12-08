/// Where the map file lives. Set at build time:
/// `--dart-define=MAP_TILES_URL=https://<worker>.workers.dev/tiles/arish-20261203.pmtiles`.
/// Empty means no map is configured and the picker says so instead of
/// failing; the address can still be typed.
abstract final class MapEndpoints {
  static const String tilesUrl = String.fromEnvironment('MAP_TILES_URL');

  static bool get configured => tilesUrl.isNotEmpty;
}
