import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_order.dart';
import '../domain/rider_stop.dart';
import 'rider_map_pin.dart';
import 'rider_order_sections.dart';

/// How tall the map is. Two ends of one delivery fit in a block this size on a
/// phone without taking the whole screen away from the cash and the steps.
const _mapHeight = 220.0;

/// Both ends of the job on one map: where the food is, and where it goes.
///
/// The rider's card already carries both pins (0154 sends them), the screen
/// already routes to each of them one at a time through the phone's maps app,
/// and nothing ever showed the two together. This is that view and nothing
/// else: it draws two labelled points, it does not move, and every button on
/// the screen stays where it was.
///
/// What it shows in each case, and why:
/// - no map file in this build: nothing at all. The screen is what it was
///   before this block existed, because a missing map is a fact about the
///   build, not about the delivery, and the Directions buttons still work.
/// - a stop with no pin (an address saved without a point, 0175): the card
///   says which end cannot be shown and points at the address and Directions
///   below it. A map with one end on it answers nothing: the question is where
///   the two places are relative to each other.
/// - pins outside the map file's own bounds: the card says the map does not
///   cover them, with no retry, because retrying cannot change that.
/// - the map failing to load: the notice, with a retry, as the customer side
///   does.
class RiderStopsMap extends StatelessWidget {
  const RiderStopsMap({
    super.key,
    required this.order,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.openArchive,
    this.readStyle,
  });

  final RiderOrder order;

  /// The same file the customer side draws, so the rider and the customer are
  /// never looking at two different maps of the same town.
  final String tilesUrl;

  /// How the archive is opened and the style read: null means the real ones, a
  /// test hands in its own so the failure and uncovered paths can run.
  final MapArchiveOpen? openArchive;
  final MapStyleRead? readStyle;

  @override
  Widget build(BuildContext context) {
    if (tilesUrl.isEmpty) return const SizedBox.shrink();
    final l10n = RiderLocalizations.of(context);
    final from = order.branchLocation;
    final to = order.customerLocation;
    if (from == null || to == null) {
      return OrderSection(
        title: l10n.riderMapSection,
        children: [_sentence(context, _missing(l10n, from: from, to: to))],
      );
    }
    return OrderSection(
      title: l10n.riderMapSection,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            height: _mapHeight,
            child: PinsMap(
              pins: [_pickup(from, l10n), _drop(to, l10n)],
              tilesUrl: tilesUrl,
              openArchive: openArchive,
              readStyle: readStyle,
              failureMessage: l10n.riderMapFailed,
              failureDetail: l10n.riderMapFailedDetail,
              retryLabel: l10n.riderMapRetry,
              uncovered: _uncovered(context, l10n),
              // Room for the word above one dot and the word below the other,
              // and for the licence credit the map keeps in its bottom corner:
              // a label under the credit is a label nobody reads. A job in this
              // town can be seven kilometres long, which is wider than the box
              // at the map's usual floor, so the floor is two steps lower than
              // the shop map's.
              fitPadding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xl + AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.xl * 2,
              ),
              fitMinZoom: 10,
            ),
          ),
        ),
      ],
    );
  }

  MapPin _pickup(RiderPin pin, RiderLocalizations l10n) => MapPin(
    id: 'pickup',
    latitude: pin.lat,
    longitude: pin.lon,
    width: RiderMapPin.width,
    height: RiderMapPin.height,
    child: RiderMapPin(
      label: l10n.riderMapPickupPin,
      dotColor: AppColors.primary,
      labelAbove: true,
    ),
  );

  MapPin _drop(RiderPin pin, RiderLocalizations l10n) => MapPin(
    id: 'drop',
    latitude: pin.lat,
    longitude: pin.lon,
    width: RiderMapPin.width,
    height: RiderMapPin.height,
    child: RiderMapPin(
      label: l10n.riderMapDropPin,
      dotColor: AppColors.textPrimary,
      labelAbove: false,
    ),
  );

  /// What the map's box says when the file has no tiles for these places.
  ///
  /// Not the error state and not a retry: the connection can be perfect and the
  /// map still cannot show a point outside the area it was cut for. It says so,
  /// and says what still works, which is the address and Directions below.
  Widget _uncovered(BuildContext context, RiderLocalizations l10n) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          l10n.riderMapUncovered,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.riderMapUncoveredHint,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    ),
  );

  /// Which end has no pin, in the rider's words.
  String _missing(
    RiderLocalizations l10n, {
    required RiderPin? from,
    required RiderPin? to,
  }) {
    if (from == null && to == null) return l10n.riderMapNoPoints;
    return from == null ? l10n.riderMapNoPickup : l10n.riderMapNoDrop;
  }

  Widget _sentence(BuildContext context, String text) => Text(
    text,
    style: Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: AppColors.textSecondary),
  );
}
