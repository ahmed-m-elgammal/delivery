import 'dart:async';
import 'dart:ui' show ImageByteFormat;

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../data/map_band_reader.dart';
import '../data/map_tile_log.dart';

/// Watches the map's own pixels until something has been drawn on it.
///
/// The picker used to learn this from the tile provider, which only works on a
/// cold start: vector_map_tiles serves a warm start from its disk cache without
/// ever calling the provider, so the indicator stayed up over a fully drawn map
/// for as long as the screen was open, and its spinner kept the frame loop
/// running the whole time. Pixels cannot be served from a cache that skips the
/// provider, so this is the signal that survives both launches.
///
/// What it compares against matters more than that it compares. The first
/// version used the style's `background` layer (#cccccc), a colour the screen
/// never shows at these zooms, and read the band at pixelRatio 0.15, which
/// blended the grid lines into the land. Both mistakes pushed the reading
/// towards the middle, and the indicator cleared with zero tiles arrived. The
/// reference is the `earth` fill now, the readback is at ratio 1.0, and the
/// threshold is a number measured between a blank band and a drawn one.
class MapDrawWatch extends StatefulWidget {
  const MapDrawWatch({
    super.key,
    required this.placeholderRgb,
    required this.onDrawn,
    required this.child,
  });

  /// The colour the map paints where no tile has been drawn: the style's
  /// `earth` fill. Null when it could not be read, in which case the watch does
  /// not run at all: a probe comparing against a colour the map is not painted
  /// in clears the indicator at a meaningless moment, which is what the first
  /// version of this watch did.
  final int? placeholderRgb;

  /// Called once, on the first reading where the band has stopped being mostly
  /// the placeholder colour.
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
  int _samples = 0;

  /// The band has drawn something once the share of it still at the placeholder
  /// colour falls below this.
  ///
  /// Both ends are measured, not chosen. On this emulator, band x 20-80 and
  /// y 25-75, read at pixelRatio 1.0:
  /// - a blank map is 90.3 per cent #e0e0e0 placeholder and 9.1 per cent
  ///   #bababa grid lines, so the blank share is about 0.90;
  /// - a drawn map is 53.2 per cent #e0e0e0 land, 29.3 per cent water, 3.4 per
  ///   cent white roads and labels, so the blank share is about 0.53.
  /// The threshold sits in that gap, nearer the drawn end so a band that has
  /// only just started to fill does not clear the indicator. The test beside
  /// map_band_reader.dart paints a blank, a partly drawn and a drawn band and
  /// asserts this number is between them.
  static const _drawnBelow = 0.72;

  /// Read at the screen's own ratio: at 0.15 the readback blended the grid
  /// lines into the land and produced colours the screen never shows. Fewer
  /// pixels are read by striding over them instead.
  static const _pixelRatio = 1.0;
  static const _stride = 2;

  static const _every = AppDuration.mapProbe;
  static const _tolerance = 6;

  /// The probe stops itself after this many readings, drawn or not.
  ///
  /// A phone with no usable network never draws, and a timer that keeps reading
  /// the map every 180 ms for as long as the screen is open is a cost paid by
  /// exactly the users this indicator exists for. Sixty readings is about
  /// eleven seconds, well past the slowest map this lane has measured; after
  /// that the indicator stays up and the probe is off, so the worst case is a
  /// spinner that is wrong, not a phone that keeps reading its own pixels.
  static const _maxSamples = 60;

  @override
  void initState() {
    super.initState();
    if (widget.placeholderRgb == null || !MapTileLog.probeEnabled) return;
    // The first reading is taken as soon as the map has painted a frame, not
    // one interval later: the band has to be read while it is still blank for
    // the blank end of the threshold to be measured at all.
    WidgetsBinding.instance.addPostFrameCallback((_) => _sample());
    _timer = Timer.periodic(_every, (_) => _sample());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _sample() async {
    if (_drawn || _reading || !mounted) return;
    if (_samples >= _maxSamples) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _samples++;
    _reading = true;
    final watch = Stopwatch()..start();
    try {
      final boundary = _key.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) return;
      final placeholder = widget.placeholderRgb;
      if (placeholder == null) return;
      // toImageSync rasterises the current layer tree without waiting on the
      // raster thread. The awaited toImage cost 409 ms cold and 969 ms warm
      // against a 26 to 40 ms raster, a visible stall on every open.
      final image = boundary.toImageSync(pixelRatio: _pixelRatio);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      final width = image.width;
      final height = image.height;
      image.dispose();
      if (data == null || width == 0 || height == 0) return;
      final share = blankShareOf(
        data.buffer.asUint8List(),
        width: width,
        height: height,
        placeholder: placeholder,
        tolerance: _tolerance,
        stride: _stride,
      );
      watch.stop();
      MapTileLog.bandRead?.call(share, watch.elapsedMilliseconds);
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
