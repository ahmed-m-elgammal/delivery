import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'map_tile_loading_indicator.dart';

/// The spinner over a map that has nothing drawn on it yet.
///
/// It appears on one condition and no other: the map has asked the provider for
/// a tile and none has come back. That is a fetch that is really outstanding, so
/// the spinner is always telling the truth about a wait that exists.
///
/// The condition is read from the two facts [FirstTileProvider] reports, on
/// every build, not from a timer:
/// - a warm start never asks the provider for anything, so it never shows the
///   spinner and never flashes one over a drawn map;
/// - a device whose first request is slow still gets the spinner when that
///   request finally goes out, however late that is, instead of being written
///   off as idle once and left blank;
/// - a phone with no usable network does ask, so the spinner shows and is then
///   taken down by [giveUpAfter] rather than staying for the session.
///
/// What this replaces was a pixel probe. It cost 1.4 to 2.2 seconds a readback
/// and its first reading came back as an already-drawn map: a measurement that
/// outlives the state it measures cannot report on that state. Its two
/// successors here - a delay before showing and a single idle timer that wrote
/// the map off for good - each failed in its own way, and both are gone.
class MapFirstTileWatch extends StatefulWidget {
  const MapFirstTileWatch({
    super.key,
    required this.firstTileArrived,
    required this.anyTileRequested,
    this.giveUpAfter = AppDuration.mapIndicatorBound,
  });

  /// Whether a tile's bytes have come back from the provider.
  final bool firstTileArrived;

  /// Whether the map has asked the provider for a tile at all. False on a warm
  /// start, where the cache answers before the provider is reached.
  final bool anyTileRequested;

  /// The longest the spinner can stay once a fetch is outstanding.
  final Duration giveUpAfter;

  @override
  State<MapFirstTileWatch> createState() => _MapFirstTileWatchState();
}

class _MapFirstTileWatchState extends State<MapFirstTileWatch> {
  Timer? _bound;
  bool _gaveUp = false;

  @override
  void initState() {
    super.initState();
    if (widget.firstTileArrived) return;
    _bound = Timer(widget.giveUpAfter, () {
      if (!mounted) return;
      setState(() => _gaveUp = true);
    });
  }

  @override
  void didUpdateWidget(MapFirstTileWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The bound exists for a fetch that never comes back. Once bytes have
    // arrived there is nothing left for it to end.
    if (widget.firstTileArrived) {
      _bound?.cancel();
      _bound = null;
    }
  }

  @override
  void dispose() {
    _bound?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waiting =
        widget.anyTileRequested && !widget.firstTileArrived && !_gaveUp;
    return waiting
        ? const MapTileLoadingIndicator(overMap: true)
        : const SizedBox.shrink();
  }
}
