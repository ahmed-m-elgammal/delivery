import 'dart:typed_data';

/// Where the map's own band sits inside the map widget, as fractions of it.
///
/// The band is the part of the map that changes when tiles draw. The app bar
/// and the buttons below the map are outside the map widget entirely, the
/// credit sits at the bottom edge outside the band, and the pin sits at the
/// centre inside it - its share is small enough to sit inside the tolerance.
const bandLeft = 0.2;
const bandRight = 0.8;
const bandTop = 0.25;
const bandBottom = 0.75;

/// The colour the map paints where no tile has been drawn: the style's `earth`
/// fill, #f7f2e9 in the bundled style. It is also the colour of drawn land,
/// which is why it is not the release condition on its own.
///
/// It moved with the style on 17 Dec 2026, when the ground went from grey
/// #e0e0e0 to warm paper so white roads read against it. The caller that reads
/// the screen passes the style's own colour (MapDrawWatch takes it from the
/// parsed style), so this default is for callers that have none - the tests.
/// The two checked-in screenshots in `test/fixtures` are captures of the older
/// style and the tests that read them pass #e0e0e0 explicitly rather than this
/// value: they are still real renders, and the grid they also measure is the
/// map package's own colour, which no style change can move.
const placeholderRgb = 0xF7F2E9;

/// The colour of the package's placeholder grid lines, #bababa, measured from a
/// screenshot of a blank map on this emulator. A drawn tile paints over the
/// grid whatever it draws - land, water, desert - so this is the number that
/// falls when a tile arrives and the placeholder number cannot move.
///
/// It is a measurement of a colour the package owns, not a style value. The
/// test beside this file pins both ends against screenshots of this emulator
/// checked into `test/fixtures` - a blank band reads placeholder 0.905 and grid
/// 0.089, the same map drawn reads 0.459 and 0.000 - which catches a change to
/// this reader. It cannot catch the package painting a different grid: that
/// needs a fresh screenshot, and the map-check job is what produces one.
const placeholderGridRgb = 0xBABABA;

/// What one reading of the band saw.
typedef BandReading = ({double placeholder, double grid});

/// The shares of the band still showing the placeholder colour and still
/// showing the placeholder grid, from an image of the map at `width` by
/// `height` pixels.
///
/// Both are needed because neither is enough:
/// - [BandReading.placeholder] falls as soon as anything that is not land
///   paints - water, roads, labels - so it clears the indicator early, and it
///   never moves on a view that is all land.
/// - [BandReading.grid] falls as tiles cover the grid, whatever they draw, so
///   it is the one that works on a desert view, and it clears later.
///
/// Measured on screenshots of this emulator, band x 20-80 / y 25-75:
/// - blank map: 90.3 per cent #e0e0e0 and 9.1 per cent #bababa grid, so
///   placeholder 0.903 and grid 0.091.
/// - drawn map over the sea at El Arish: 53.2 per cent #e0e0e0 land, 29.3 per
///   cent water, 3.4 per cent white roads and labels, so placeholder 0.532 and
///   grid 0.000.
///
/// The image must be read at pixelRatio 1.0. At 0.15 the readback is 62 by 137
/// for the map, and bilinear resampling blends the grid into the land; those
/// blends average about 205, which is within tolerance of the style's #cccccc
/// background, and the first version of the probe read 0.214 on a band that was
/// entirely blank and cleared the indicator with zero tiles arrived.
BandReading bandSharesOf(
  Uint8List rgba, {
  required int width,
  required int height,
  int placeholder = placeholderRgb,
  int grid = placeholderGridRgb,
  int tolerance = 6,
  int stride = 2,
}) {
  if (width <= 0 ||
      height <= 0 ||
      rgba.length < width * height * 4) {
    return (placeholder: 0, grid: 0);
  }
  final pr = (placeholder >> 16) & 0xff;
  final pg = (placeholder >> 8) & 0xff;
  final pb = placeholder & 0xff;
  final gr = (grid >> 16) & 0xff;
  final gg = (grid >> 8) & 0xff;
  final gb = grid & 0xff;
  final x0 = (width * bandLeft).round();
  final x1 = (width * bandRight).round();
  final y0 = (height * bandTop).round();
  final y1 = (height * bandBottom).round();
  var sampled = 0;
  var atPlaceholder = 0;
  var atGrid = 0;
  final step = stride < 1 ? 1 : stride;
  for (var y = y0; y < y1; y += step) {
    for (var x = x0; x < x1; x += step) {
      final i = (y * width + x) * 4;
      sampled++;
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      if ((r - pr).abs() <= tolerance &&
          (g - pg).abs() <= tolerance &&
          (b - pb).abs() <= tolerance) {
        atPlaceholder++;
      } else if ((r - gr).abs() <= tolerance &&
          (g - gg).abs() <= tolerance &&
          (b - gb).abs() <= tolerance) {
        atGrid++;
      }
    }
  }
  if (sampled == 0) return (placeholder: 0, grid: 0);
  return (placeholder: atPlaceholder / sampled, grid: atGrid / sampled);
}
