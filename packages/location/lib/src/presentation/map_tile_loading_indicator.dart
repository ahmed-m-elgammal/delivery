import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/map_tile_log.dart';

/// A spinner for one of the map's two waits, and the only thing that says a
/// wait is happening at all.
///
/// The picker has a spinner while the archive and the style load, and then it
/// used to show the grid with nothing on it: the pin, the credit and the grid's
/// own lines, with nothing saying tiles are still coming. The same widget is
/// used for that second wait so the two look the same to a user, and it reports
/// its own life through [MapTileLog] because whether it ever leaves is the
/// question the bench has to answer, and a screenshot cannot.
class MapTileLoadingIndicator extends StatefulWidget {
  const MapTileLoadingIndicator({super.key, this.overMap = false});

  /// Over the map the indicator sits at the bottom edge, clear of the pin and
  /// the credit; before the map exists there is nothing to clear and it is
  /// centred in an empty screen.
  final bool overMap;

  @override
  State<MapTileLoadingIndicator> createState() =>
      _MapTileLoadingIndicatorState();
}

class _MapTileLoadingIndicatorState extends State<MapTileLoadingIndicator> {
  /// Which of the three instances this is, for the log. The two pre-map
  /// spinners are the same wait and the same tag.
  String get _where => widget.overMap ? 'over-map' : 'pre-map';

  @override
  void initState() {
    super.initState();
    MapTileLog.indicatorShown?.call(_where);
  }

  @override
  void dispose() {
    MapTileLog.indicatorGone?.call(_where);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spinner = SizedBox.square(
      dimension: AppSize.spinner,
      child: CircularProgressIndicator(strokeWidth: AppSize.spinnerStroke),
    );
    if (!widget.overMap) return Center(child: spinner);
    return Align(
      alignment: AlignmentDirectional.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 48),
        child: spinner,
      ),
    );
  }
}
