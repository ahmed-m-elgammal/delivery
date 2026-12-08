import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart';

/// The map's style, read from our own copy of the Protomaps v4 light layers.
///
/// The package's own `ProtomapsThemes.lightV4()` cannot be used here: every one
/// of its ten symbol layers asks for its text through a `format` expression,
/// and vector_tile_renderer 6.1.0 has no `format` operator, so each text field
/// parses to null, the text layers are dropped, and the map draws no names at
/// all, in any language, silently. Our copies keep the same 71 layers and
/// change only what this renderer cannot read: the ten text fields ask for
/// `name:ar` (or `name:en`) and fall back to `name` instead of using `format`,
/// the two pois `in`+`literal` constructs are plain arrays because the parser
/// wants a string there, and the font is one plain "Noto Sans Regular" instead
/// of a case expression the font parser would read as a family called "case".
///
/// Neither file carries glyph or sprite URLs: this renderer draws labels as
/// Flutter text under that font family and fetches neither.
///
/// One ceiling to know before touching a text-size in these files: this
/// renderer drops a point label once its line box passes about 31.4 logical px,
/// and the box comes from the font's vertical metrics, not from the style (it
/// ignores text-line-height). The bundled Noto Sans Arabic carries Noto Sans's
/// own metrics (hhea 1069/-293/0), a 1.362em box, so the largest text-size that
/// survives is 23. Our biggest label is places_locality at 22.0 on z15, a 30.0
/// box, and that is the largest this app can ever draw: places_subplace reaches
/// 24.0 only at z18, and the map stops at maxZoom 15.0 (maximumZoom 15 on the
/// tile layer), so it is unreachable. A text-size above 23 in this font
/// disappears silently, which is the same class of failure as `format` above.
class MapTheme {
  const MapTheme._();

  // The two files must keep different `id`s. VectorTileLayerOptions
  // .hasRenderDifferences compares theme.id to decide whether to throw the tile
  // caches away, and vector_map_tiles also keys a global theme cache by it
  // (vector_tile_loading_cache.dart), so the same id in both files would leave
  // the previous language's tiles on screen after a switch and nothing would
  // fail. The test beside this class pins it.
  static const _arabic =
      'packages/location/assets/map/style_v4_light_ar.json';
  static const _english =
      'packages/location/assets/map/style_v4_light_en.json';

  /// Parsed once per language, not on every visit to the map.
  static final Map<bool, Future<Theme>> _cache = {};

  /// The style for [languageCode]: the Arabic labels when the app is Arabic,
  /// the English ones otherwise. A failed read is not cached, so the next visit
  /// tries again.
  static Future<Theme> load(String languageCode) async {
    final arabic = languageCode == 'ar';
    final cached = _cache[arabic];
    if (cached != null) return cached;
    try {
      final raw = await rootBundle.loadString(arabic ? _arabic : _english);
      final theme = ThemeReader().read(jsonDecode(raw) as Map<String, dynamic>);
      _cache[arabic] = Future.value(theme);
      return theme;
    } on Object {
      _cache.remove(arabic);
      rethrow;
    }
  }
}
