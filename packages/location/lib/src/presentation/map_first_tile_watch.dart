import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'map_tile_loading_indicator.dart';

/// The spinner over a map that has nothing drawn on it yet.
///
/// It appears on one condition and no other: the map has asked the provider for
/// a tile and that first fetch has not finished. That is a fetch really
/// outstanding, so the spinner always tells the truth about a wait that exists.
///
/// The condition is read from the two facts [FirstTileProvider] reports, on
/// every build, not from a timer:
/// - a warm start never asks the provider for anything, so it never shows the
///   spinner and never flashes one over a drawn map;
/// - a device whose first request is slow still gets the spinner when that
///   request finally goes out, however late that is, instead of being written
///   off as idle once and left blank;
/// - a first fetch that fails counts as finished, so a broken archive does not
///   hold a spinner over a map that is throwing rather than drawing.
///
/// [giveUpAfter] is the backstop for a request that never comes back at all. It
/// starts when this widget mounts, which is when the map appears and not when
/// the first request goes out, and that is deliberate: a device slow enough to
/// take longer than the backstop to issue its first request never shows the
/// spinner at all, because the wait is over by the time a request exists. The
/// blank grid is the safe direction there; a spinner that cannot be trusted is
/// not.
///
/// What this replaces was a pixel probe. It cost 1.4 to 2.2 seconds a readback
/// and its first reading came back as an already-drawn map: a measurement that
/// outlives the state it measures cannot report on that state. Its two
/// successors here - a delay before showing and a single idle timer that wrote
/// the map off for good - each failed in its own way, and both are gone.
class MapFirstTileWatch extends StatefulWidget {
  const MapFirstTileWatch({
    super.key,
    required this.firstTileSettled,
    required this.anyTileRequested,
    this.giveUpAfter = AppDuration.mapIndicatorBound,
  });

  /// Whether the first fetch has finished, either way: bytes came back, or it
  /// failed. Both mean nothing more is coming for that request.
  final bool firstTileSettled;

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
    if (widget.firstTileSettled) return;
    _bound = Timer(widget.giveUpAfter, () {
      if (!mounted) return;
      setState(() => _gaveUp = true);
    });
  }

  @override
  void didUpdateWidget(MapFirstTileWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The backstop exists for a fetch that never comes back. Once the first
    // one has settled, either way, there is nothing left for it to end.
    if (widget.firstTileSettled) {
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
        widget.anyTileRequested && !widget.firstTileSettled && !_gaveUp;
    return waiting
        ? const MapTileLoadingIndicator(overMap: true)
        : const SizedBox.shrink();
  }
}
