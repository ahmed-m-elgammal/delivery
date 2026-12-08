import 'dart:async';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../data/map_tile_log.dart';

/// Watches the map's own pixels until something has been drawn on it.
///
/// The picker used to learn this from the tile provider, which only works on a
/// cold start: vector_map_tiles serves a warm start from its disk cache without
/// ever calling the provider, so the indicator stayed up over a fully drawn map
/// for as long as the screen was open, and its spinner kept the frame loop
/// running the whole time. Pixels cannot be served from a cache that skips the
/// provider, so this is the signal that survives both launches.
class MapDrawWatch extends StatefulWidget {
  const MapDrawWatch({
    super.key,
    required this.backgroundRgb,
    required this.onDrawn,
    required this.child,
  });

  /// The style's own background colour: what the map shows where no tile has
  /// been drawn.
  final int backgroundRgb;

  /// Called once, on the first reading where most of the band is something
  /// other than the background.
  final VoidCallback onDrawn;

  final Widget child;

  @override
  State<MapDrawWatch> createState() => _MapDrawWatchState();
}

class _MapDrawWatchState extends State<MapDrawWatch> {
  final _key = GlobalKey();
  Timer? _timer;
  bool _drawn = false;
  bool _reading = false;

  /// Below this share of the sampled band still at the background colour, the
  /// map has drawn something. A blank band is background plus the grid's own
  /// lines, which are thin; the pin and the credit are outside the band on
  /// purpose. The value is provisional until the bench's two-sided check passes
  /// - cold-slow high then a drop, cold-fast a quick drop - and every reading
  /// is logged so it can be judged from data rather than from this comment.
  static const _drawnBelow = 0.5;

  /// Small on purpose: a probe must not cost what it measures, and this one
  /// runs a few times a second until the map draws.
  static const _pixelRatio = 0.15;
  static const _every = Duration(milliseconds: 180);
  static const _tolerance = 6;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_every, (_) => _sample());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _sample() async {
    if (_drawn || _reading) return;
    _reading = true;
    final watch = Stopwatch()..start();
    try {
      final boundary = _key.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      final image = await boundary.toImage(pixelRatio: _pixelRatio);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final width = image.width;
      final height = image.height;
      image.dispose();
      if (data == null || width == 0 || height == 0) return;
      final bytes = data.buffer.asUint8List();
      final background = widget.backgroundRgb;
      final red = (background >> 16) & 0xff;
      final green = (background >> 8) & 0xff;
      final blue = background & 0xff;
      var sampled = 0;
      var atBackground = 0;
      // The middle band is the map: the app bar and the buttons below it are
      // outside it, and so is the indicator at the bottom edge.
      for (var y = (height * 0.25).round(); y < (height * 0.75).round(); y++) {
        for (var x = (width * 0.2).round(); x < (width * 0.8).round(); x++) {
          final i = (y * width + x) * 4;
          sampled++;
          if ((bytes[i] - red).abs() <= _tolerance &&
              (bytes[i + 1] - green).abs() <= _tolerance &&
              (bytes[i + 2] - blue).abs() <= _tolerance) {
            atBackground++;
          }
        }
      }
      if (sampled == 0) return;
      final share = atBackground / sampled;
      watch.stop();
      MapTileLog.drawShare?.call(share, watch.elapsedMilliseconds);
      if (share >= _drawnBelow) return;
      _drawn = true;
      _timer?.cancel();
      widget.onDrawn();
    } on Object {
      // A readback that failed says nothing about the map: try again next tick.
    } finally {
      _reading = false;
    }
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(key: _key, child: widget.child);
}
