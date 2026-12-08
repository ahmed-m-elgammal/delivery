import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'map_tile_loading_indicator.dart';

/// The spinner over a map that has nothing drawn on it yet: shown late, and
/// always taken down.
///
/// Every signal this replaces failed open. The provider's first tile is exact
/// when it fires and silent on a warm start, where the tiles come out of the
/// package's cache and the provider is never called. The map's own pixels cost
/// 1.4 to 2.2 seconds a readback on this emulator and the first reading came
/// back as a drawn map, so the probe could not see the state it existed to
/// detect. A colour threshold was measured against a colour the screen never
/// shows.
///
/// So this one only counts time, and it has three ways out:
/// - [firstTileArrived]: a tile's bytes came back. The cold case, about 456 ms
///   on the fast link once the first request has gone out.
/// - nothing was ever requested: the tiles are coming from the cache, so there
///   is no fetch to wait for and the spinner clears at once rather than sitting
///   over a map that is already drawn. On both measured cold runs the first
///   request went out 282, 317 and 653 ms after the map appeared, across three
///   cold runs, so [idleAfter] is about twice the slowest of them.
///
/// What it does not do is keep the spinner off a warm map. A warm start paints
/// in about a second, and there is no signal for "drawn" any more, so the
/// spinner shows there too and can sit over a drawn map for its last half
/// second: measured at 2196 to 3185 ms on a warm run whose map was drawn by
/// about 2700. That is the price of having no drawn signal, and it is bounded
/// and short where the old probe's was neither. The cost of that margin is the one case
///   this gives up on: a device slow enough to take more than [idleAfter] to
///   issue its first request shows no spinner at all, so its user gets a blank
///   grid with nothing saying tiles are coming. That is the original defect and
///   it is the safer of the two failures - a blank grid resolves itself in
///   seconds, a spinner over a drawn map does not.
/// - [giveUpAfter]: the bound. A phone with no usable network ends with a
///   spinner that went away, not one that stays for the session.
class MapFirstTileWatch extends StatefulWidget {
  const MapFirstTileWatch({
    super.key,
    required this.firstTileArrived,
    required this.anyTileRequested,
    this.appearAfter = AppDuration.mapIndicatorDelay,
    this.idleAfter = AppDuration.mapIndicatorIdle,
    this.giveUpAfter = AppDuration.mapIndicatorBound,
  });

  /// Whether a tile's bytes have come back from the provider.
  final bool firstTileArrived;

  /// Whether the map has asked the provider for a tile at all. False on a warm
  /// start, where the cache answers before the provider is reached.
  final bool anyTileRequested;

  /// How long the map has to stay quiet before the spinner appears, so a warm
  /// start never shows it and never flashes.
  final Duration appearAfter;

  /// How long without a single request means nothing is being fetched.
  final Duration idleAfter;

  /// The longest the spinner can stay.
  final Duration giveUpAfter;

  @override
  State<MapFirstTileWatch> createState() => _MapFirstTileWatchState();
}

class _MapFirstTileWatchState extends State<MapFirstTileWatch> {
  Timer? _appear;
  Timer? _idle;
  Timer? _bound;
  bool _show = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    if (widget.firstTileArrived) {
      _finished = true;
      return;
    }
    _appear = Timer(widget.appearAfter, () {
      if (!mounted || _finished || widget.firstTileArrived) return;
      setState(() => _show = true);
    });
    _idle = Timer(widget.idleAfter, () {
      if (!mounted || _finished || widget.anyTileRequested) return;
      _finish();
    });
    _bound = Timer(widget.giveUpAfter, () {
      if (!mounted || _finished) return;
      _finish();
    });
  }

  @override
  void didUpdateWidget(MapFirstTileWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.firstTileArrived && !_finished) _finish();
  }

  void _finish() {
    _finished = true;
    _appear?.cancel();
    _idle?.cancel();
    _bound?.cancel();
    if (!_show) return;
    setState(() => _show = false);
  }

  @override
  void dispose() {
    _appear?.cancel();
    _idle?.cancel();
    _bound?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _show
      ? const MapTileLoadingIndicator(overMap: true)
      : const SizedBox.shrink();
}
