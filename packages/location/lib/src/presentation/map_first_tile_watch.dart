import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'map_tile_loading_indicator.dart';

/// The spinner over a map that has nothing drawn on it yet.
///
/// It appears on one condition and no other: at least one tile request is in
/// flight and no bytes have come back yet. That is a fetch really outstanding,
/// so the spinner always tells the truth about a wait that exists.
///
/// The condition is read from the two facts [FirstTileProvider] reports, on
/// every build, not from a timer:
/// - a warm start never asks the provider for anything, so it never shows the
///   spinner and never flashes one over a drawn map;
/// - a device whose first request is slow still gets the spinner when that
///   request finally goes out, however late that is, instead of being written
///   off as idle once and left blank;
/// - a failed fetch only clears it when it was the last request in flight. One
///   bad tile among the first screen's eight leaves seven outstanding and the
///   spinner up, where settling on the first outcome would have taken it down
///   over a map with seven tiles still coming;
/// - a map the user has moved never shows it. The spinner is for the initial
///   load: tiles fetched after a gesture are the pan's own and the package fills
///   them in, which is what every map does. Without that, a warm open - which
///   never reaches the provider, so nothing ever arrives - would flash a spinner
///   over a drawn map on the first pan.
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
    required this.outstanding,
    required this.arrived,
    required this.userMoved,
    this.giveUpAfter = AppDuration.mapIndicatorBound,
  });

  /// How many tile requests are in flight. Zero on a warm start, where the
  /// package's cache answers before the provider is reached.
  final int outstanding;

  /// Whether any tile's bytes have come back. A fetch that failed is not an
  /// arrival, so this stays false when every request in flight has failed.
  final bool arrived;

  /// Whether the user has moved the map. Once they have, the initial load is
  /// over and the spinner belongs to nobody.
  final bool userMoved;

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
    _bound = Timer(widget.giveUpAfter, () {
      if (!mounted) return;
      setState(() => _gaveUp = true);
    });
  }

  @override
  void didUpdateWidget(MapFirstTileWatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The backstop exists for a fetch that never comes back. Once bytes have
    // arrived there is nothing left for it to end.
    if (widget.arrived) {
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
    final waiting = widget.outstanding > 0 &&
        !widget.arrived &&
        !widget.userMoved &&
        !_gaveUp;
    return waiting
        ? const MapTileLoadingIndicator(overMap: true)
        : const SizedBox.shrink();
  }
}
