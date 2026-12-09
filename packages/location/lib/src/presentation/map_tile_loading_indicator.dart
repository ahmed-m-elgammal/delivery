import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../data/map_tile_log.dart';

/// The spinner that sits over a map whose first tiles have not arrived yet.
///
/// The other wait - the archive opening, before there is a map at all - is
/// `MapLoadingState`, which says what it is waiting for in words. This one has
/// a drawn map behind it and only has to say "still coming", so it stays a
/// spinner, at the bottom edge where it is clear of the pin and the credit.
///
/// It reports its own life through [MapTileLog] under the `over-map` tag,
/// because a spinner stuck over a drawn map would otherwise read as healthy:
/// with the tag, the question a run asks is whether `over-map` has a gone.
class MapTileLoadingIndicator extends StatefulWidget {
  const MapTileLoadingIndicator({super.key});

  @override
  State<MapTileLoadingIndicator> createState() =>
      _MapTileLoadingIndicatorState();
}

class _MapTileLoadingIndicatorState extends State<MapTileLoadingIndicator> {
  @override
  void initState() {
    super.initState();
    MapTileLog.indicatorShown?.call('over-map');
  }

  @override
  void dispose() {
    MapTileLog.indicatorGone?.call('over-map');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.bottomCenter,
      child: Padding(
        // one tap target above the edge: clear of the credit in the corner and
        // of the pin in the middle
        padding: const EdgeInsets.only(bottom: AppSize.tapTarget),
        child: const AppSpinner(),
      ),
    );
  }
}
