import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import 'widgets/dashed_map_placeholder.dart';

/// The full-screen pin picker: the map, the pin in the middle of it, "use my
/// location", and a confirm button at the bottom. It pops with the point the
/// customer chose, and the address step saves that point.
///
/// Full screen rather than a box inside the address form: the map needs the
/// room to be read, its pan would fight a scrolling form, and the form's Save
/// button belongs where it is.
class PinPickerScreen extends StatefulWidget {
  const PinPickerScreen({
    required this.locationService,
    this.initial,
    this.viewModel,
    super.key,
  });

  final LocationService locationService;

  /// The point the address already has, or null. Null does not arm confirm:
  /// the map opens on the launch city through its camera, and the pin only
  /// exists once the customer has moved it.
  final LocationFix? initial;

  /// Test hook; null creates the real view model.
  final PinPickerViewModel? viewModel;

  @override
  State<PinPickerScreen> createState() => _PinPickerScreenState();
}

class _PinPickerScreenState extends State<PinPickerScreen> {
  late final PinPickerViewModel _viewModel;
  bool _ownsViewModel = false;
  /// The map said it cannot be drawn: the pin is not drawn over its notice.
  bool _mapBroken = false;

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
  }

  @override
  void dispose() {
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(title: l10n.pinPickerTitle),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          final pin = _viewModel.pin;
          return Column(
            children: [
              // the map ends above the bar, so the credit in its corner is
              // never covered by the confirm button
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: PinMap(
                        pin: pin,
                        onPinChanged: _viewModel.setPin,
                        onBroken: (broken) {
                          if (broken == _mapBroken) return;
                          setState(() => _mapBroken = broken);
                        },
                        unavailable: const Center(child: DashedMapPlaceholder()),
                      ),
                    ),
                    // the pin is the middle of the map: the map moves under it
                    if (!_mapBroken)
                      Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: Transform.translate(
                            offset: const Offset(0, -AppSize.tapTarget / 2),
                            // muted until a point exists: a full-strength
                            // pin over the launch city would read as chosen
                            child: Opacity(
                              opacity: pin == null ? 0.4 : 1,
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
                      if (_viewModel.failure != null) ...[
                        Text(
                          l10n.locationUnavailable,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.error),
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
                      AppButton(
                        label: l10n.pinConfirm,
                        onPressed: pin == null
                            ? null
                            : () => Navigator.of(context).pop(pin),
                      ),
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
