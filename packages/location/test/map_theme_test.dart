import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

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
}
