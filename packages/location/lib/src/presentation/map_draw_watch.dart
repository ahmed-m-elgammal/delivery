import 'dart:async';
import 'dart:ui' show ImageByteFormat;

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../data/map_band_reader.dart';
import '../data/map_tile_log.dart';

/// Watches the map's own pixels until something has been drawn on it.
///
/// A bench diagnostic, not the app's loading signal. The indicator that used to
/// release on these readings is [MapFirstTileWatch] now: a readback cost 1.4 to
/// 2.2 seconds of frame time on this emulator and the first reading came back
/// as an already-drawn map, so the pixels could not see the state they existed
/// to detect. This stays because the readings are the only record of what the
/// band looks like during a run, and it is mounted only when the bench installs
/// a reader ([MapTileLog.bandRead]).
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
  /// the placeholder colour. The bench passes a no-op: it wants the readings,
  /// and this only stops the probe reading further.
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
  /// What the number means: the share of the band still showing the placeholder
  /// colour, falling from about 0.90 on a blank map to about 0.53 on a drawn one
  /// over the sea. It clears as soon as anything that is not land paints, which
  /// is why it is not the only release: drawn land is the placeholder colour
  /// itself, so on a view with no water or roads this number never moves.
  ///
  /// Measured on this emulator, band x 20-80 / y 25-75, at pixelRatio 1.0:
  /// blank 0.903 (90.3 per cent #e0e0e0 plus 9.1 per cent #bababa grid), drawn
  /// over the sea at El Arish 0.532. The 0.05 between the blank reading and this
  /// threshold is half the grid's own 0.091 share, so the grid alone can never
  /// cross it.
  static const _placeholderBelow = 0.85;

  /// The release that works on a view with nothing but land in it.
  ///
  /// A drawn tile paints over the placeholder grid whatever it draws, so the
  /// grid share falls from about 0.091 on a blank band to 0.000 on a drawn one,
  /// land included. It falls later than the placeholder share - the grid is only
  /// gone where tiles have arrived - so this is the slow, sure release and the
  /// placeholder is the fast one.
  static const _gridBelow = 0.03;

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
      // The cap releases too. A map that never draws leaves the probe with
      // nothing to say, and the worst case has to be a late clear rather than a
      // spinner that stays for the session.
      _timer?.cancel();
      _timer = null;
      _release();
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
      final shares = bandSharesOf(
        data.buffer.asUint8List(),
        width: width,
        height: height,
        placeholder: placeholder,
        tolerance: _tolerance,
        stride: _stride,
      );
      watch.stop();
      MapTileLog.bandRead?.call(
        shares.placeholder,
        shares.grid,
        watch.elapsedMilliseconds,
      );
      if (shares.placeholder >= _placeholderBelow &&
          shares.grid >= _gridBelow) {
        return;
      }
      _timer?.cancel();
      _release();
    } on Object {
      // A readback that failed says nothing about the map: try again next tick.
    } finally {
      _reading = false;
    }
  }

  void _release() {
    if (_drawn) return;
    _drawn = true;
    widget.onDrawn();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(key: _key, child: widget.child);
}
