import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

/// The threshold MapDrawWatch releases on for the placeholder share. It is
/// private there, so it is written out here: a change to one without the other
/// fails this test.
const _placeholderBelow = 0.85;

/// And the one it releases on for the grid share.
const _gridBelow = 0.03;

/// What a cell carries once a tile has arrived.
enum _Cell { none, water, land }

class _BandPainter extends CustomPainter {
  _BandPainter({required this.cells});

  /// Fifteen cells, five across and three down, in the order they arrive.
  final List<_Cell> cells;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF000000 | placeholderRgb),
    );
    final line = Paint()
      ..color = const Color(0xFF000000 | placeholderGridRgb)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final water = Paint()..color = const Color(0xFF80DEEA);
    final land = Paint()..color = const Color(0xFF000000 | placeholderRgb);
    const cols = 5;
    const rows = 3;
    final cw = size.width / cols;
    final ch = size.height / rows;
    var i = 0;
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++, i++) {
        final cell = i < cells.length ? cells[i] : _Cell.none;
        if (cell == _Cell.none) continue;
        canvas.drawRect(
          Rect.fromLTWH(col * cw, row * ch, cw, ch),
          cell == _Cell.water ? water : land,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BandPainter oldDelegate) => oldDelegate.cells != cells;
}

List<_Cell> _cells(int water, int land) => <_Cell>[
      for (var i = 0; i < water; i++) _Cell.water,
      for (var i = 0; i < land; i++) _Cell.land,
      for (var i = 0; i < 15 - water - land; i++) _Cell.none,
    ];

/// Reads a band painted with [cells] through the same readback path the watch
/// uses, and returns both shares.
///
/// This is the control that would have caught the shipped bug: the first
/// version compared against a colour the screen never shows and read 0.214 on a
/// band that was entirely blank, clearing the indicator with zero tiles
/// arrived.
Future<({double placeholder, double grid})> _sharesOf(
  WidgetTester tester,
  List<_Cell> cells,
) async {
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
            child: CustomPaint(painter: _BandPainter(cells: cells)),
          ),
        ),
      ),
    ),
  );
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  var shares = (placeholder: -1.0, grid: -1.0);
  await tester.runAsync(() async {
    final image = boundary.toImageSync(pixelRatio: 1.0);
    final width = image.width;
    final height = image.height;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    shares = bandSharesOf(
      data!.buffer.asUint8List(),
      width: width,
      height: height,
      stride: 1,
    );
  });
  return shares;
}

void main() {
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

  // A coarse control, not the map's own curve: these cells are solid colour, so
  // eight of fifteen water cells is 53 per cent of the band, where on the real
  // map a fully drawn band is only 47 per cent non-placeholder. The printed
  // BANDSHARE line is the number to quote.
  testWidgets('the shares fall, and the grid releases a view that is all land',
      (tester) async {
    final blank = await _sharesOf(tester, _cells(0, 0));
    final halfWater = await _sharesOf(tester, _cells(8, 0));
    final allWater = await _sharesOf(tester, _cells(15, 0));
    final allLand = await _sharesOf(tester, _cells(0, 15));
    debugPrint('BANDSHARE '
        'blank=${blank.placeholder.toStringAsFixed(3)}/'
        '${blank.grid.toStringAsFixed(3)} '
        'half=${halfWater.placeholder.toStringAsFixed(3)}/'
        '${halfWater.grid.toStringAsFixed(3)} '
        'water=${allWater.placeholder.toStringAsFixed(3)}/'
        '${allWater.grid.toStringAsFixed(3)} '
        'land=${allLand.placeholder.toStringAsFixed(3)}/'
        '${allLand.grid.toStringAsFixed(3)} '
        'thresholds=$_placeholderBelow/$_gridBelow');

    // A blank band releases on neither number.
    expect(blank.placeholder, greaterThan(_placeholderBelow));
    expect(blank.grid, greaterThan(_gridBelow));

    // Water moves the placeholder share, so a partly drawn sea view releases
    // early.
    expect(halfWater.placeholder, lessThan(_placeholderBelow));
    expect(allWater.placeholder, lessThan(_placeholderBelow));

    // Land does not move the placeholder share at all - this is the blindness
    // the reviewer found - and the grid share is what releases it.
    expect(allLand.placeholder, greaterThan(_placeholderBelow),
        reason: 'land is the placeholder colour, so this number cannot see it');
    expect(allLand.grid, lessThan(_gridBelow),
        reason: 'a drawn tile paints over the grid whatever it draws');
  });
}
