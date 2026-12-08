import 'dart:math' as math;
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What one readback of the map's band saw.
typedef PaintReading = ({int colors, double offModal, bool painted});

/// Whether the map has painted anything, from the app's own pixels.
///
/// It looks at the middle band of the screen, which is the map: the app bar and
/// the confirm bar are outside it. A blank map is a flat colour plus the pin and
/// the credit; a drawn one has roads, labels and land in it. Both numbers are
/// returned, so the call can be checked rather than believed.
///
/// It lives in its own file because the bench that uses it is already long
/// enough to hit the repository's file size rule.
class PaintProbe {
  PaintProbe(this.boundaryKey);

  /// The whole screen, so the check can look at the map's own band.
  final GlobalKey boundaryKey;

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
    var total = 0;
    for (var y = (height * 0.25).round(); y < (height * 0.75).round(); y += 2) {
      for (var x = (width * 0.2).round(); x < (width * 0.8).round(); x += 2) {
        final i = (y * width + x) * 4;
        final key =
            (bytes[i] >> 4) << 8 |
            (bytes[i + 1] >> 4) << 4 |
            (bytes[i + 2] >> 4);
        counts[key] = (counts[key] ?? 0) + 1;
        total++;
      }
    }
    if (total == 0) return null;
    final colors = counts.length;
    final offModal = 1 - counts.values.reduce(math.max) / total;
    return (
      colors: colors,
      offModal: offModal,
      painted: colors >= 8 && offModal > 0.03,
    );
  }
}
