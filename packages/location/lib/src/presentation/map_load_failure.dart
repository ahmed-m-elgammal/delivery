import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/location_localizations.dart';

/// The map's own failure, said out loud.
///
/// The picker had no state for this. An archive that did not open drew the
/// caller's wireframe placeholder, which reads as a design element; a first
/// screen whose tiles all failed drew an empty map with a pin on it and no
/// words at all. Both are the same fact - the map cannot be drawn - and both
/// now say so, with the one control that can change it.
///
/// It sits where the map would be, on the screen's own background, so it covers
/// the grid and the pin rather than sitting under them.
class MapLoadFailure extends StatelessWidget {
  const MapLoadFailure({
    super.key,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  /// The notice in the language [context] is in. One place, so the map and any
  /// later caller say the same two words.
  factory MapLoadFailure.of(BuildContext context, {required VoidCallback onRetry}) {
    final l10n = LocationLocalizations.of(context);
    return MapLoadFailure(
      message: l10n.mapFailed,
      retryLabel: l10n.mapRetry,
      onRetry: onRetry,
    );
  }

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: retryLabel,
                kind: AppButtonKind.secondary,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
