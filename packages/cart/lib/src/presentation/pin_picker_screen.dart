import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';

/// The full-screen pin picker: the map, the pin in the middle of it, "use my
/// location", and a confirm button at the bottom. It pops with the point the
/// customer chose, and the address step saves that point.
///
/// Full screen rather than a box inside the address form: the map needs the
/// room to be read, its pan would fight a scrolling form, and the form's Save
/// button belongs where it is.
///
/// The customer's job here is to choose an address, not to look at a map, so
/// none of the map's own states is allowed to be a dead end: the two buttons
/// under it work whether or not the map was ever drawn, and when it was not,
/// a third one goes back to the address form where the address is typed.
class PinPickerScreen extends StatefulWidget {
  const PinPickerScreen({
    required this.locationService,
    this.initial,
    this.viewModel,
    this.tilesUrl = MapEndpoints.tilesUrl,
    this.openArchive,
    this.readStyle,
    super.key,
  });

  final LocationService locationService;

  /// The point the address already has, or null. Null does not arm confirm:
  /// the map opens on the launch city through its camera, and the pin only
  /// exists once the customer has moved it.
  final LocationFix? initial;

  /// Test hook; null creates the real view model.
  final PinPickerViewModel? viewModel;

  /// Test hooks: the map's own inputs, handed straight through. They are here
  /// so the picker's three map states - the wait, no map file, and a map that
  /// failed - can be built in a test and looked at, which is the only way those
  /// states are checked by anything but a screenshot. Null means the app's own.
  final String tilesUrl;
  final MapArchiveOpen? openArchive;
  final MapStyleRead? readStyle;

  @override
  State<PinPickerScreen> createState() => _PinPickerScreenState();
}

class _PinPickerScreenState extends State<PinPickerScreen> {
  late final PinPickerViewModel _viewModel;
  bool _ownsViewModel = false;

  /// What the map can draw. The pin is only drawn over a drawn map, and the
  /// way out of the screen is offered whenever it cannot be: a pin in the
  /// middle of a wait or a failure notice reads as a point on a map that is
  /// not there.
  PinMapStatus _mapStatus = PinMapStatus.loading;

  bool get _mapDrawn => _mapStatus == PinMapStatus.ready;

  /// The map will not be drawn this time round: there is no point to open it
  /// on, there is no map file, the one there is failed, or the point is on
  /// ground the map was never cut over. The wait is not this - a wait that
  /// offered its own escape would put a button on the bar and take it away
  /// again on every single open.
  bool get _mapStuck =>
      _viewModel.openingPoint == null ||
      _mapStatus == PinMapStatus.unavailable ||
      _mapStatus == PinMapStatus.failed ||
      _mapStatus == PinMapStatus.outsideCoverage;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        PinPickerViewModel(
          locationService: widget.locationService,
          initial: widget.initial,
        );
    // the position the phone already knows, asked for once and without a
    // dialog, so the map can open on the customer rather than on a place
    // nobody chose
    _viewModel.openOnKnownPosition();
  }

  @override
  void dispose() {
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  void _onMapStatus(PinMapStatus status) {
    if (status == _mapStatus) return;
    setState(() => _mapStatus = status);
  }

  /// No map file in this build. The map puts this on its own surface, so it
  /// stands on the same ground as the wait and the failure either side of it.
  ///
  /// One line and nothing else: the two ways to finish are the buttons under
  /// it, and a sentence naming them again is the screen talking over itself.
  Widget _mapMissing(CartLocalizations l10n) =>
      AppEmptyState(title: l10n.pinMapEmptyTitle);

  /// Nothing to open the map on: the address has no point and the phone has
  /// not said where it is. One line, on the map's own surface, and the buttons
  /// under it are the two ways to a point. Opening the map on a place nobody
  /// chose is the one thing this screen will not do.
  Widget _noPoint(CartLocalizations l10n) =>
      AppEmptyState(title: l10n.pinMapNoPointTitle);

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(title: l10n.pinPickerTitle),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          final pin = _viewModel.pin;
          final centre = _viewModel.openingPoint;
          // a point the map refused to show is still the customer's, but the
          // map is not asked to open on it: it would draw nothing
          final shown = _viewModel.pinOutside ? null : pin;
          return Column(
            children: [
              // the map ends above the bar, so the credit in its corner is
              // never covered by the confirm button
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: centre == null
                          ? MapStateSurface(
                              child: _viewModel.centre == null
                                  ? _noPoint(l10n)
                                  : const MapOutsideNotice(),
                            )
                          : PinMap(
                              pin: shown,
                              centre: centre,
                              onPinChanged: _viewModel.setPin,
                              onStatus: _onMapStatus,
                              onCoverage: _viewModel.setCoverage,
                              onOutsideTap: _viewModel.markOutsideTap,
                              tilesUrl: widget.tilesUrl,
                              openArchive: widget.openArchive,
                              readStyle: widget.readStyle,
                              unavailable: _mapMissing(l10n),
                            ),
                    ),
                    // The pin is the middle of the map: the map moves under
                    // it. Drawn only when the middle of the map is the
                    // customer's own point. When it is not - the point is
                    // outside the archive and the map is standing on the
                    // phone's position instead - a pin there would say the
                    // point is somewhere it is not, and the line under the map
                    // would be contradicting the picture.
                    if (_mapDrawn && !_viewModel.pinOutside)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: Transform.translate(
                              offset: const Offset(0, -AppSize.tapTarget / 2),
                              // muted until a point exists: a full-strength
                              // pin over a point nobody chose would read as
                              // chosen
                              child: Opacity(
                                opacity: shown == null ? 0.4 : 1,
                                child: const Icon(
                                  Icons.location_on,
                                  color: AppColors.primary,
                                  size: AppSize.tapTarget,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_viewModel.pinOutside ||
                          _viewModel.outsideTap) ...[
                        Text(
                          l10n.pinOutsideMap,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.error),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ] else if (_viewModel.failure != null) ...[
                        Text(
                          l10n.locationUnavailable,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.error),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ] else if (_mapStuck && _viewModel.located) ...[
                        // with no map there is nothing to see the point on, so
                        // the only sign it was taken is this line
                        Text(
                          l10n.locationFound,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      AppButton(
                        label: l10n.useMyLocation,
                        kind: AppButtonKind.secondary,
                        loading: _viewModel.locating,
                        onPressed: _viewModel.useMyLocation,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      // Only the map's own screen earns the filled button: it
                      // is the one where the customer can see the point they
                      // are committing. Without a map the emphasis belongs to
                      // the action that gives them a point at all.
                      AppButton(
                        label: l10n.pinConfirm,
                        kind: _mapDrawn
                            ? AppButtonKind.primary
                            : AppButtonKind.secondary,
                        onPressed: pin == null || _viewModel.pinOutside
                            ? null
                            : () => Navigator.of(context).pop(pin),
                      ),
                      if (_mapStuck) ...[
                        const SizedBox(height: AppSpacing.xs),
                        AppButton(
                          label: l10n.pinTypeAddress,
                          kind: AppButtonKind.text,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
