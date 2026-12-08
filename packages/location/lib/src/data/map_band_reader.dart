import 'dart:typed_data';

/// Where the map's own band sits inside the map widget, as fractions of it.
///
/// The band is the part of the map that changes when tiles draw. The app bar
/// and the buttons below the map are outside the map widget entirely, the
/// credit sits at the bottom edge, and the pin sits at the centre, inside the
/// band - its share is small enough to sit inside the tolerance below.
const bandLeft = 0.2;
const bandRight = 0.8;
const bandTop = 0.25;
const bandBottom = 0.75;

/// The share of the band's pixels that are still the placeholder colour, from
/// an image of the map at `width` by `height` pixels.
///
/// This is the number the indicator clears on, so it has to be a measurement
/// rather than an artifact of the readback. Two things make it one:
///
/// - [placeholder] is the colour the map actually paints where nothing has been
///   drawn: the style's `earth` fill, #e0e0e0 in the bundled style. The style's
///   `background` layer (#cccccc) is never visible at the zooms the picker
///   opens at, and a blank band reads 0.000 against it, so a probe comparing
///   against it clears the indicator before any tile has arrived.
/// - The image must be read at pixelRatio 1.0. At 0.15 the readback is 62 by
///   137 for the map, and bilinear resampling blends the #bababa grid lines
///   into the #e0e0e0 land; those blends average about 205, which is within
///   tolerance of #cccccc, so the old probe read 0.214 on a band that was
///   entirely blank.
///
/// Measured on screenshots of this emulator, band x 20-80 / y 25-75:
/// - blank map: 90.3 per cent #e0e0e0 and 9.1 per cent #bababa grid, so the
///   blank share is about 0.90 (the grid lines count as not placeholder).
/// - drawn map: 53.2 per cent #e0e0e0 land, 29.3 per cent water, 3.4 per cent
///   white roads and labels, so the blank share is about 0.53.
/// The threshold sits between those two, and the test beside this file paints
/// a blank, a partly drawn and a drawn band and asserts it does.
double blankShareOf(
  Uint8List rgba, {
  required int width,
  required int height,
  required int placeholder,
  int tolerance = 6,
  int stride = 2,
}) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) return 0;
  final red = (placeholder >> 16) & 0xff;
  final green = (placeholder >> 8) & 0xff;
  final blue = placeholder & 0xff;
  final x0 = (width * bandLeft).round();
  final x1 = (width * bandRight).round();
  final y0 = (height * bandTop).round();
  final y1 = (height * bandBottom).round();
  var sampled = 0;
  var atPlaceholder = 0;
  final step = stride < 1 ? 1 : stride;
  for (var y = y0; y < y1; y += step) {
    for (var x = x0; x < x1; x += step) {
      final i = (y * width + x) * 4;
      sampled++;
      if ((rgba[i] - red).abs() <= tolerance &&
          (rgba[i + 1] - green).abs() <= tolerance &&
          (rgba[i + 2] - blue).abs() <= tolerance) {
        atPlaceholder++;
      }
    }
  }
  if (sampled == 0) return 0;
  return atPlaceholder / sampled;
}
