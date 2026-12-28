import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

Future<Map<String, dynamic>> _rawStyle(String language) async {
  final raw = await rootBundle.loadString(
    'packages/location/assets/map/style_v4_light_$language.json',
  );
  return (jsonDecode(raw) as Map).cast<String, dynamic>();
}

Map<String, dynamic> _layer(Map<String, dynamic> style, String id) =>
    (style['layers'] as List).cast<Map<String, dynamic>>().firstWhere(
      (layer) => layer['id'] == id,
    );

Map<String, dynamic> _paint(Map<String, dynamic> style, String id) =>
    (_layer(style, id)['paint'] as Map).cast<String, dynamic>();

double _luminance(String hex) {
  final value = int.parse(hex.substring(1), radix: 16);
  return 0.2126 * ((value >> 16) & 0xff) +
      0.7152 * ((value >> 8) & 0xff) +
      0.0722 * (value & 0xff);
}

/// The reason this package ships its own copy of the Protomaps layers: the
/// package's lightV4() text fields use a `format` expression the renderer does
/// not implement, so every text layer is dropped and the map draws no names.
/// These assertions are what would have caught that: the style has to parse
/// into layers that carry text, in both languages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final language in ['en', 'ar']) {
    test('the $language style keeps its text layers', () async {
      final theme = await MapTheme.load(language);
      final symbolLayers = theme.layers
          .where((layer) => layer.type == vtr.ThemeLayerType.symbol)
          .length;
      // the exact numbers, not thresholds: the theme this replaced parsed to
      // 63 layers and 2 symbol layers, which any "greater than" would accept
      expect(symbolLayers, 10);
      expect(theme.layers.length, 71);
    });
  }

  test('the two styles carry different ids', () async {
    final english = await MapTheme.load('en');
    final arabic = await MapTheme.load('ar');
    // VectorTileLayerOptions.hasRenderDifferences compares theme.id to decide
    // whether to rebuild the tile caches, and vector_map_tiles keys a global
    // theme cache by it too. So the ids are what re-theme the map when the app
    // language changes, and the same id in both files would leave the previous
    // language on screen with nothing failing.
    expect(arabic.id, isNot(english.id));
  });

  for (final language in ['en', 'ar']) {
    test(
      'the $language style keeps earth, water, blocks and roads apart',
      () async {
        final style = await _rawStyle(language);
        final earth = _paint(style, 'earth')['fill-color'] as String;
        final earthLum = _luminance(earth);

        final buildings = _paint(style, 'buildings');
        expect(buildings['fill-opacity'], 1);
        expect(buildings['fill-outline-color'], isA<String>());
        expect(
          _luminance(buildings['fill-color'] as String),
          lessThan(earthLum - 20),
        );

        final sand = _paint(style, 'landuse_sand')['fill-color'] as String;
        final beach = _paint(style, 'landuse_beach')['fill-color'] as String;
        expect(sand, isNot(earth));
        expect(beach, isNot(earth));
        expect(beach, isNot(sand));

        final water = _paint(style, 'water')['fill-color'] as String;
        expect(_luminance(water), lessThan(earthLum - 40));

        final park =
            (_paint(style, 'landuse_park')['fill-color'] as List).last
                as String;
        expect(_luminance(park), lessThan(earthLum - 20));

        final minor = _paint(style, 'roads_minor')['line-color'] as String;
        final minorCasing =
            _paint(style, 'roads_minor_casing')['line-color'] as String;
        final major = _paint(style, 'roads_major')['line-color'] as String;
        final majorCasing =
            _paint(style, 'roads_major_casing_late')['line-color'] as String;
        final highway = _paint(style, 'roads_highway')['line-color'] as String;
        expect(_luminance(minorCasing), lessThan(_luminance(minor) - 40));
        expect(_luminance(majorCasing), lessThan(_luminance(major) - 40));
        expect(major, isNot('#ffffff'));
        expect(highway, isNot('#ffffff'));
        expect(major, isNot(highway));
      },
    );

    test('the $language style shows POI icons one zoom band earlier', () async {
      final style = await _rawStyle(language);
      expect(_layer(style, 'pois')['minzoom'], 13);
      expect(_layer(style, 'pois')['layout'], contains('icon-image'));
      expect(_layer(style, 'places_subplace').containsKey('minzoom'), isFalse);
    });
  }

  test('both languages paint the same map', () async {
    final english = await _rawStyle('en');
    final arabic = await _rawStyle('ar');
    for (final id in [
      'earth',
      'water',
      'buildings',
      'roads_minor',
      'roads_major',
      'roads_highway',
      'pois',
    ]) {
      expect(_paint(arabic, id), _paint(english, id), reason: id);
    }
  });
}
