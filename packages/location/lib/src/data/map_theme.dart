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
/// survives is 23. Our biggest label is places_locality at z15 on 22, a 30.0
/// box; places_subplace reaches 24 only at z18, past the last zoom in the file.
/// A text-size above 23 in this font disappears silently, which is the same
/// class of failure as the `format` operator above.
class MapTheme {
  const MapTheme._();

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
