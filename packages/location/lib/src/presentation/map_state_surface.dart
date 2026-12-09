import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The surface every map state sits on.
///
/// The map's area is a large block, and a state drawn straight onto the screen
/// background reads as a block that failed to paint rather than as a block
/// that has something to say. One quiet fill behind all three states - the
/// wait, the missing map and the failed one - gives the area an edge the eye
/// can read, and gives the three the same ground so they look like one screen
/// in three moods rather than three different screens.
///
/// It also means the caller's fallback widget does not have to know what the
/// map's surface is: the map puts it there for every state it can be in.
class MapStateSurface extends StatelessWidget {
  const MapStateSurface({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: AppColors.quietSurface, child: child);
  }
}
