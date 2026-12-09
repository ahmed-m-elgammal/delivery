import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/location_localizations.dart';
import '../data/map_tile_log.dart';

/// The picker's first wait, said out loud: the archive opening and the style
/// being read, before there is a map to draw.
///
/// It replaces a bare spinner on an empty field. A spinner alone says that
/// something is happening and nothing else, and on a slow link - the case this
/// screen exists to survive - it cannot be told from a screen that never
/// painted. Words are what separate a wait from a failure, and these are the
/// same words, in the same shape, as the empty and failed states either side of
/// this one.
///
/// It reports its own life through [MapTileLog] under the `pre-map` tag, which
/// is what the bench counts to know when the map replaced the wait. The tag is
/// not decoration: the over-map indicator uses the same hook, and without the
/// tag a log could not tell a spinner that never left a drawn map from this one.
class MapLoadingState extends StatefulWidget {
  const MapLoadingState({super.key});

  @override
  State<MapLoadingState> createState() => _MapLoadingStateState();
}

class _MapLoadingStateState extends State<MapLoadingState> {
  @override
  void initState() {
    super.initState();
    MapTileLog.indicatorShown?.call('pre-map');
  }

  @override
  void dispose() {
    MapTileLog.indicatorGone?.call('pre-map');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocationLocalizations.of(context);
    return AppLoadingState(
      title: l10n.mapLoading,
      message: l10n.mapLoadingHint,
    );
  }
}
