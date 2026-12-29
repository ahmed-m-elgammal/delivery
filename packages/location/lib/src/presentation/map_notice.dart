import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/location_localizations.dart';

/// What the map says when it cannot draw what it was asked to draw.
///
/// Both notices are the map's own words and nothing else. They deliberately say
/// nothing about the other ways to set a point: those belong to whoever is
/// showing the map - the picker's own buttons - and a map that wrote them into
/// its own notice would be guessing at a screen it does not own.

/// The map file is configured and could not be drawn: the design system's error
/// state, which says what happened, why, and offers the one control that can
/// change it.
class MapFailedNotice extends StatelessWidget {
  const MapFailedNotice({required this.onRetry, super.key});

  /// Re-opens the archive and re-reads the style, which is the only thing a
  /// customer can do about it.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = LocationLocalizations.of(context);
    return AppErrorState(
      message: l10n.mapFailed,
      detail: l10n.mapFailedDetail,
      retryLabel: l10n.mapRetry,
      onRetry: onRetry,
    );
  }
}

/// The point is on ground the archive has no tiles for.
///
/// Not a failure, so not the error state: nothing is wrong with the connection
/// or with the file, the file simply does not reach this far. It offers no
/// retry for the same reason - trying again would draw the same nothing.
class MapOutsideNotice extends StatelessWidget {
  const MapOutsideNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = LocationLocalizations.of(context);
    return AppEmptyState(
      title: l10n.mapOutsideCoverage,
      message: l10n.mapOutsideCoverageDetail,
    );
  }
}
