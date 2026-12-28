import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

import 'map_endpoints.dart';

/// The POI icons the style asks for through `icon-image`.
///
/// The worker that serves the archive also serves the Protomaps v4 light
/// sprite at `<origin>/assets/sprites/v4/light@2x.{json,png}`. Only 53 keys are
/// in that sheet, so a POI kind without an icon still keeps its name.
class MapSprites {
  const MapSprites._();

  static final _cache = <String, Future<SpriteStyle?>>{};

  /// The sprites for the configured archive's worker, or null when no map is
  /// configured or the sheet cannot be read. Never throws: icons are optional,
  /// the map is not.
  static Future<SpriteStyle?> load() {
    final base = MapEndpoints.assetsBase;
    if (base == null) return Future.value(null);
    return _loadOnce(base, http.get);
  }

  /// Visible for tests: reads the sheet under [assetsBase] with [get].
  @visibleForTesting
  static Future<SpriteStyle?> loadFrom(
    Uri assetsBase, {
    required Future<http.Response> Function(Uri uri) get,
  }) => _loadOnce(assetsBase, get);

  static Future<SpriteStyle?> _loadOnce(
    Uri base,
    Future<http.Response> Function(Uri uri) get,
  ) {
    final key = base.toString();
    return _cache[key] ??= _fetch(base, get).then<SpriteStyle?>(
      (sprites) {
        if (sprites == null) _cache.remove(key);
        return sprites;
      },
      onError: (Object _) {
        _cache.remove(key);
        return null;
      },
    );
  }

  static Future<SpriteStyle?> _fetch(
    Uri base,
    Future<http.Response> Function(Uri uri) get,
  ) async {
    final root = base.toString().replaceFirst(RegExp(r'/+$'), '');
    final jsonResponse = await get(Uri.parse('$root/sprites/v4/light@2x.json'));
    if (jsonResponse.statusCode != 200) return null;
    final decoded = jsonDecode(jsonResponse.body);
    if (decoded is! Map<String, dynamic>) return null;
    final pngResponse = await get(Uri.parse('$root/sprites/v4/light@2x.png'));
    if (pngResponse.statusCode != 200 || pngResponse.bodyBytes.isEmpty) {
      return null;
    }
    final bytes = Uint8List.fromList(pngResponse.bodyBytes);
    return SpriteStyle(
      atlasProvider: () async => bytes,
      index: vtr.SpriteIndexReader().read(decoded),
    );
  }
}
