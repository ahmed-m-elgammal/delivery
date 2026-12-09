import 'dart:math' as math;
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What one readback of the map's band saw.
///
/// [blankShare] is the share of the band still showing the colour the blank map
/// had before any tile landed. Colours and off-modal share are confounded by
/// what is under the camera - a viewport over open water has a low off-modal
/// share however few tiles loaded - so this is the direct measure of how much
/// of the map is still placeholder rather than drawn tile.
typedef PaintReading = ({
  int colors,
  double offModal,
  bool painted,
  double? blankShare,
});

/// Whether the map has painted anything, from the app's own pixels.
///
/// It looks at the middle band of the screen, which is the map: the app bar, the
/// confirm bar and the credit at the bottom edge are outside it, and the pin
/// sits at the centre, inside it. A blank map is a flat colour plus the grid
/// lines and the pin; a drawn one has roads, labels, water and land in it. Both
/// numbers are returned, so the call can be checked rather than believed.
///
/// It lives in its own file because the bench that uses it is already long
/// enough to hit the repository's file size rule.
class PaintProbe {
  PaintProbe(this.boundaryKey);

  /// The whole screen, so the check can look at the map's own band.
  final GlobalKey boundaryKey;

  /// The exact colour of the blank map, learned from the first probe that saw
  /// no paint. Null until then, and null if the first probe already saw paint.
  int? blankRgb;

  /// Null when there was nothing to read: no boundary yet, or an image with no
  /// pixels in the sampled band.
  Future<PaintReading?> read() async {
    final boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    // small on purpose: the probe is not allowed to cost what it measures
    final image = await boundary.toImage(pixelRatio: 0.15);
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    final width = image.width;
    final height = image.height;
    image.dispose();
    if (data == null || width == 0 || height == 0) return null;
    final bytes = data.buffer.asUint8List();
    final counts = <int, int>{};
    final exact = <int, int>{};
    var total = 0;
    for (var y = (height * 0.25).round(); y < (height * 0.75).round(); y += 2) {
      for (var x = (width * 0.2).round(); x < (width * 0.8).round(); x += 2) {
        final i = (y * width + x) * 4;
        final key =
            (bytes[i] >> 4) << 8 |
            (bytes[i + 1] >> 4) << 4 |
            (bytes[i + 2] >> 4);
        counts[key] = (counts[key] ?? 0) + 1;
        final rgb = bytes[i] << 16 | bytes[i + 1] << 8 | bytes[i + 2];
        exact[rgb] = (exact[rgb] ?? 0) + 1;
        total++;
      }
    }
    if (total == 0) return null;
    final colors = counts.length;
    final offModal = 1 - counts.values.reduce(math.max) / total;
    final painted = colors >= 8 && offModal > 0.03;
    // The blank map's colour is the modal colour of a map with nothing on it.
    // Learned once, before any paint, and then used as the reference for how
    // much of the band is still placeholder.
    final modal = exact.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    if (!painted && blankRgb == null) blankRgb = modal;
    final reference = blankRgb;
    return (
      colors: colors,
      offModal: offModal,
      painted: painted,
      blankShare: reference == null
          ? null
          : (exact[reference] ?? 0) / total,
    );
  }
}
