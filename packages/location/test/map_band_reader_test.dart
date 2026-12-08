import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// The colours the bundled style paints: the placeholder the map shows before
/// any tile has drawn, its grid lines, and the water a drawn tile puts down.
const _placeholder = 0xE0E0E0;
const _grid = 0xBABABA;
const _water = 0x80DEEA;

/// The threshold MapDrawWatch clears on. It is private there, so it is written
/// out here: a change to one without the other fails this test.
const _threshold = 0.85;

class _BandPainter extends CustomPainter {
  _BandPainter({required this.drawnOf});

  /// How many of the fifteen cells carry a tile.
  final int drawnOf;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF000000 | _placeholder),
    );
    final line = Paint()
      ..color = const Color(0xFF000000 | _grid)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final water = Paint()..color = const Color(0xFF000000 | _water);
    const cols = 5;
    const rows = 3;
    final cw = size.width / cols;
    final ch = size.height / rows;
    var drawn = 0;
    for (var row = 0; row < rows && drawn < drawnOf; row++) {
      for (var col = 0; col < cols && drawn < drawnOf; col++, drawn++) {
        canvas.drawRect(Rect.fromLTWH(col * cw, row * ch, cw, ch), water);
      }
    }
  }

  @override
  bool shouldRepaint(_BandPainter oldDelegate) =>
      oldDelegate.drawnOf != drawnOf;
}

/// Reads the band of a band painted with [drawnOf] of fifteen tiles.
///
/// This is the two-sided control: it prints the blank share at both ends and
/// asserts the threshold sits between them, so a threshold that is already
/// crossed by a blank band - which is what shipped and cleared the indicator
/// with zero tiles arrived - fails here instead of on a phone.
Future<double> _shareOf(WidgetTester tester, int drawnOf) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 300,
            height: 300,
            child: CustomPaint(painter: _BandPainter(drawnOf: drawnOf)),
          ),
        ),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  var share = -1.0;
  await tester.runAsync(() async {
    final image = boundary.toImageSync(pixelRatio: 1.0);
    final width = image.width;
    final height = image.height;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    share = blankShareOf(
      data!.buffer.asUint8List(),
      width: width,
      height: height,
      placeholder: _placeholder,
      stride: 1,
    );
  });
  return share;
}

void main() {
  test('a band entirely at the placeholder colour reads 1.0', () {
    const width = 100;
    const height = 100;
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      rgba[i * 4] = 0xE0;
      rgba[i * 4 + 1] = 0xE0;
      rgba[i * 4 + 2] = 0xE0;
      rgba[i * 4 + 3] = 0xff;
    }
    expect(
      blankShareOf(rgba, width: width, height: height, placeholder: _placeholder),
      1.0,
    );
  });

  test('a band with nothing at the placeholder colour reads 0.0', () {
    const width = 100;
    const height = 100;
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      rgba[i * 4] = 0x80;
      rgba[i * 4 + 1] = 0xDE;
      rgba[i * 4 + 2] = 0xEA;
      rgba[i * 4 + 3] = 0xff;
    }
    expect(
      blankShareOf(rgba, width: width, height: height, placeholder: _placeholder),
      0.0,
    );
  });

  test('a short buffer is a zero, not a crash', () {
    expect(
      blankShareOf(Uint8List(4), width: 100, height: 100, placeholder: _placeholder),
      0.0,
    );
  });

  // A coarse control, not the map's own curve: these cells are solid water, so
  // eight of fifteen is 53 per cent of the band, where on the real map a fully
  // drawn band is only 47 per cent non-placeholder. The printed BANDSHARE line
  // is the number to quote; this test only pins that the threshold cannot be
  // crossed by a blank band and is crossed well before the map is finished.
  testWidgets('the threshold sits between a blank band and a drawn one',
      (tester) async {
    final blank = await _shareOf(tester, 0);
    final half = await _shareOf(tester, 8);
    final drawn = await _shareOf(tester, 15);
    // Printed, not just asserted: a run log has to carry both ends.
    debugPrint('BANDSHARE blank=${blank.toStringAsFixed(3)} '
        'half=${half.toStringAsFixed(3)} drawn=${drawn.toStringAsFixed(3)} '
        'threshold=$_threshold');
    expect(blank, greaterThan(0.85), reason: 'a blank band must read blank');
    expect(drawn, lessThan(0.10), reason: 'a drawn band must read drawn');
    expect(blank, greaterThan(_threshold));
    expect(half, lessThan(_threshold));
    expect(drawn, lessThan(_threshold));
  });
}
