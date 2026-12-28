import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:location/location.dart';
import 'package:location/src/data/map_sprites.dart';

const _spriteJson = {
  'cafe': {'x': 10, 'y': 20, 'width': 38, 'height': 38, 'pixelRatio': 2},
};

final _pngBytes = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]);

void main() {
  test('the assets base comes from the worker serving the archive', () {
    expect(
      MapEndpoints.assetsBaseFrom(
        'https://map.example/tiles/arish-20261203.pmtiles?v=1#x',
      ),
      Uri.parse('https://map.example/assets'),
    );
    expect(
      MapEndpoints.assetsBaseFrom('http://localhost:8787/tiles/a.pmtiles'),
      Uri.parse('http://localhost:8787/assets'),
    );
    expect(MapEndpoints.assetsBaseFrom(''), isNull);
    expect(MapEndpoints.assetsBaseFrom('not a url'), isNull);
    expect(MapEndpoints.assetsBaseFrom('/tiles/local.pmtiles'), isNull);
  });

  test('no configured archive means no sprite fetch', () async {
    expect(MapEndpoints.configured, isFalse);
    expect(await MapSprites.load(), isNull);
  });

  test(
    'loads the sheet, decodes its index and keeps the atlas bytes',
    () async {
      final requests = <Uri>[];
      final sprites = await MapSprites.loadFrom(
        Uri.parse('https://sprites.test/ok/assets/'),
        get: (uri) async {
          requests.add(uri);
          if (uri.path.endsWith('.json')) {
            return http.Response(jsonEncode(_spriteJson), 200);
          }
          return http.Response.bytes(_pngBytes, 200);
        },
      );

      expect(sprites, isNotNull);
      expect(requests, [
        Uri.parse('https://sprites.test/ok/assets/sprites/v4/light@2x.json'),
        Uri.parse('https://sprites.test/ok/assets/sprites/v4/light@2x.png'),
      ]);
      final cafe = sprites!.index.spriteByName['cafe'];
      expect(cafe, isNotNull);
      expect(cafe!.width, 38);
      expect(cafe.height, 38);
      expect(cafe.pixelRatio, 2);
      expect(await sprites.atlasProvider(), _pngBytes);
    },
  );

  test('a failed read returns null and is retried later', () async {
    final base = Uri.parse('https://sprites.test/retry/assets');
    final failed = await MapSprites.loadFrom(
      base,
      get: (uri) async => http.Response('nope', 503),
    );
    expect(failed, isNull);

    final sprites = await MapSprites.loadFrom(
      base,
      get: (uri) async {
        if (uri.path.endsWith('.json')) {
          return http.Response(jsonEncode(_spriteJson), 200);
        }
        return http.Response.bytes(_pngBytes, 200);
      },
    );
    expect(sprites, isNotNull);
  });

  test('malformed or empty sprite responses return null', () async {
    final cases = <String, Future<http.Response> Function(Uri)>{
      'http error on png': (uri) async => uri.path.endsWith('.json')
          ? http.Response(jsonEncode(_spriteJson), 200)
          : http.Response('gone', 404),
      'empty png': (uri) async => uri.path.endsWith('.json')
          ? http.Response(jsonEncode(_spriteJson), 200)
          : http.Response.bytes(const [], 200),
      'json is a list': (uri) async => http.Response('[]', 200),
      'json is broken': (uri) async => http.Response('{', 200),
      'get throws': (uri) async => throw Exception('offline'),
    };
    for (final entry in cases.entries) {
      final sprites = await MapSprites.loadFrom(
        Uri.parse('https://sprites.test/bad-${entry.key.hashCode}/assets'),
        get: entry.value,
      );
      expect(sprites, isNull, reason: entry.key);
    }
  });
}
