import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';

/// Reads a checked-in screenshot through the same reader the bench diagnostic
/// uses, at the reader's own defaults.
Future<({double placeholder, double grid})> _sharesOf(String name) async {
  final bytes = File('test/fixtures/$name').readAsBytesSync();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final shares = bandSharesOf(
    data!.buffer.asUint8List(),
    width: image.width,
    height: image.height,
  );
  image.dispose();
  return shares;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Both ends are real pixels off this emulator, not a band this test painted.
  // The version that painted its own band asserted the reader against itself:
  // it drew the grid with the reader's own constant, and a one-pixel line
  // antialiases into a colour neither comparison accepts, so it read a grid
  // share of 0.000 where the screen shows 0.089. A package that changed its
  // grid would have left that test passing.
  test('a blank map reads about 0.90 placeholder and 0.09 grid', () async {
    final shares = await _sharesOf('blank_map_band.png');
    expect(shares.placeholder, closeTo(0.90, 0.04));
    expect(shares.grid, closeTo(0.09, 0.03));
  });

  test('the same map drawn reads no grid and less placeholder', () async {
    final shares = await _sharesOf('drawn_map_band.png');
    expect(shares.grid, lessThan(0.02));
    expect(shares.placeholder, lessThan(0.85));
  });

  test('a band entirely at the placeholder colour reads 1.0 and no grid', () {
    const width = 100;
    const height = 100;
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      rgba[i * 4] = 0xE0;
      rgba[i * 4 + 1] = 0xE0;
      rgba[i * 4 + 2] = 0xE0;
      rgba[i * 4 + 3] = 0xff;
    }
    final shares = bandSharesOf(rgba, width: width, height: height);
    expect(shares.placeholder, 1.0);
    expect(shares.grid, 0.0);
  });

  test('a short buffer is a zero, not a crash', () {
    final shares = bandSharesOf(Uint8List(4), width: 100, height: 100);
    expect(shares.placeholder, 0.0);
    expect(shares.grid, 0.0);
  });
}
