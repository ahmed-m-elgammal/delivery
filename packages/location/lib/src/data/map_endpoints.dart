/// Where the map file lives. Set at build time:
/// `--dart-define=MAP_TILES_URL=https://<worker>.workers.dev/tiles/arish-20261203.pmtiles`.
/// Empty means no map is configured and the picker says so instead of
/// failing; the address can still be typed.
abstract final class MapEndpoints {
  static const String tilesUrl = String.fromEnvironment('MAP_TILES_URL');

  static bool get configured => tilesUrl.isNotEmpty;

  /// The base URL for the fonts and sprites the archive's worker serves under
  /// `/assets`, or null when [tilesUrl] is not an HTTP(S) address.
  static Uri? assetsBaseFrom(String url) {
    final tiles = Uri.tryParse(url);
    if (tiles == null || !tiles.hasScheme || tiles.host.isEmpty) return null;
    return Uri(
      scheme: tiles.scheme,
      userInfo: tiles.userInfo,
      host: tiles.host,
      port: tiles.hasPort ? tiles.port : null,
      path: '/assets',
    );
  }

  static Uri? get assetsBase => assetsBaseFrom(tilesUrl);
}
