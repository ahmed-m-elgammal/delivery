import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart';

import 'map_tile_log.dart';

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
/// One thing to know before touching a text-size in these files, and it is an
/// observation rather than a law. With the stock Noto Sans Arabic metrics the
/// locality label drew nothing at 16px on z12 and drew at 15px, and it drew
/// again once the font's vertical metrics were normalised to Noto Sans's. The
/// only size-based test to be found in the renderer is LabelSpace.canOccupy,
/// which keeps a label inside the tile clip and clear of other labels using
/// ceil(textSize * 1.28), so the likely mechanism is the taller line box pushing
/// the label out of the clip rather than a height limit. That is not confirmed.
///
/// The bundled font's ink reaches yMax 1431 and yMin -548 against an ascent of
/// 1069 and a descent of -293, so glyphs paint well outside the line box.
/// Nothing is clipped, but the box that labels are spaced by is now smaller than
/// the ink, so collision spacing is weaker than it looks and a label near a tile
/// edge can be cut by the map's own clip. One label per town, so it is a note,
/// not a bug.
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
  static final Map<bool, Future<({Theme theme, int? placeholderRgb})>> _cache =
      {};

  /// The style for [languageCode]: the Arabic labels when the app is Arabic,
  /// the English ones otherwise. A failed read is not cached, so the next visit
  /// tries again.
  static Future<Theme> load(String languageCode) async =>
      (await loadStyle(languageCode)).theme;

  /// The style and the colour the map shows where nothing has been drawn.
  ///
  /// The colour is the style's own `earth` fill, which is what covers the map
  /// before any tile paints: #e0e0e0 in the bundled style. It is deliberately
  /// not the `background` layer (#cccccc). That layer is never visible at the
  /// zooms the picker opens at, and a blank band measures 0.000 within
  /// tolerance of it, so a probe using it clears the indicator before a single
  /// tile has arrived - which is exactly what it did on 2f527c9, where the
  /// indicator cleared at 1564 ms with zero tiles arrived.
  static Future<({Theme theme, int? placeholderRgb})> loadStyle(
    String languageCode,
  ) async {
    final arabic = languageCode == 'ar';
    final cached = _cache[arabic];
    if (cached != null) return cached;
    try {
      final raw = await rootBundle.loadString(arabic ? _arabic : _english);
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final placeholderRgb = _placeholderOf(json);
      // A style whose placeholder cannot be read is not fatal - the map still
      // draws - but it leaves the draw watch with nothing to compare against,
      // so it is reported rather than silently becoming black, which is a
      // colour a style could legitimately use.
      if (placeholderRgb == null) {
        MapTileLog.failure?.call('style earth fill colour not parsed');
      }
      final style = (
        theme: ThemeReader().read(json),
        placeholderRgb: placeholderRgb,
      );
      _cache[arabic] = Future.value(style);
      return style;
    } on Object {
      _cache.remove(arabic);
      rethrow;
    }
  }

  /// Null when the style has no earth layer or a colour this cannot read: the
  /// caller must not fall back to a number, because zero is black and a style
  /// may legitimately be black.
  static int? _placeholderOf(Map<String, dynamic> json) {
    final layers = json['layers'];
    if (layers is! List) return null;
    for (final layer in layers) {
      if (layer is! Map) continue;
      if (layer['id'] != 'earth' || layer['type'] != 'fill') continue;
      final paint = layer['paint'];
      if (paint is! Map) continue;
      final colour = paint['fill-color'];
      if (colour is String) return _rgbOf(colour);
    }
    return null;
  }

  /// Plain hex only: #rgb, #rrggbb, #aarrggbb. Anything else - rgb(), hsla(), a
  /// style expression - is null, and the caller reports it rather than guessing
  /// a colour the map is not painted in.
  static int? _rgbOf(String hex) {
    var value = hex.trim();
    if (value.startsWith('#')) value = value.substring(1);
    if (value.length == 3) {
      value = value.split('').map((c) => '$c$c').join();
    } else if (value.length == 8) {
      value = value.substring(2);
    }
    if (value.length != 6) return null;
    return int.tryParse(value, radix: 16);
  }
}
