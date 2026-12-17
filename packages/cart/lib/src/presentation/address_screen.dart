import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import 'address_view_model.dart';
import 'pin_picker_screen.dart';

/// The delivery address screen, reached from checkout when the customer has no
/// address to deliver to. The point comes from the device or from the pin
/// picker (a full-screen map), and the backend saves it through `add_address`,
/// which owns the point and which address is the default.
///
/// The pin is the normal path and stays first on the screen. A customer who
/// gives no point is the exception (0175): the form still saves the typed
/// address, and the line above the button says what that costs them before they
/// tap it, because a rider with no pin drives to a phone call instead of a door.
class AddressScreen extends StatefulWidget {
  const AddressScreen({
    required this.placement,
    required this.locationService,
    this.viewModel,
    super.key,
  });

  final OrderPlacement placement;
  final LocationService locationService;

  /// Test hook; null creates the real view model.
  final AddressViewModel? viewModel;

  @override
  State<AddressScreen> createState() => _AddressScreenState();
}

class _AddressScreenState extends State<AddressScreen> {
  late final AddressViewModel _viewModel;
  late final TextEditingController _lineController;
  late final TextEditingController _phoneController;
  late final TextEditingController _labelController;
  late final TextEditingController _floorController;
  late final TextEditingController _apartmentController;
  late final TextEditingController _landmarkController;
  late final TextEditingController _noteController;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        AddressViewModel(widget.placement, widget.locationService);
    _lineController = TextEditingController(text: _viewModel.line);
    _phoneController = TextEditingController(text: _viewModel.phone);
    _labelController = TextEditingController(text: _viewModel.label);
    _floorController = TextEditingController(text: _viewModel.floor);
    _apartmentController = TextEditingController(text: _viewModel.apartment);
    _landmarkController = TextEditingController(text: _viewModel.landmark);
    _noteController = TextEditingController(text: _viewModel.note);
    _viewModel.addListener(_onChanged);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    _lineController.dispose();
    _phoneController.dispose();
    _labelController.dispose();
    _floorController.dispose();
    _apartmentController.dispose();
    _landmarkController.dispose();
    _noteController.dispose();
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// Pops with the saved address, which is what checkout retries with.
  void _onChanged() {
    final saved = _viewModel.saved;
    if (saved != null && mounted) Navigator.of(context).pop(saved);
  }

  /// The map, full screen: the customer pans or taps until the pin sits on the
  /// door, and the point that comes back is the address's own point.
  Future<void> _chooseOnMap() async {
    final chosen = await Navigator.of(context).push<LocationFix>(
      AppPageRoute<LocationFix>(
        builder: (_) => PinPickerScreen(
          locationService: widget.locationService,
          initial: _viewModel.fix,
        ),
      ),
    );
    if (chosen == null) return;
    await _viewModel.setPin(chosen, language: _language);
    _syncFills();
  }

  /// The language the geocode should answer in: the one the customer is
  /// reading, so an Arabic screen gets Arabic street names where they exist.
  String get _language => Localizations.localeOf(context).languageCode;

  /// "Use my location", and then the street that point is on.
  Future<void> _useMyLocation() async {
    await _viewModel.useMyLocation(language: _language);
    _syncFills();
  }

  /// Puts what the geocode filled into the fields the customer sees.
  ///
  /// Only the line and the label can arrive this way, and only when they were
  /// empty: the view model has already refused to fill over anything typed.
  void _syncFills() {
    if (!mounted) return;
    final line = _viewModel.filledLine;
    final label = _viewModel.filledLabel;
    if (line != null) {
      _lineController.value = TextEditingValue(
        text: line,
        selection: TextSelection.collapsed(offset: line.length),
      );
    }
    if (label != null) {
      _labelController.value = TextEditingValue(
        text: label,
        selection: TextSelection.collapsed(offset: label.length),
      );
    }
    _viewModel.consumeFills();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppAppBar(title: l10n.addressTitle),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) => SafeArea(
          child: AppContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                AppTextField(
                  label: l10n.addressLineLabel,
                  controller: _lineController,
                  maxLines: 2,
                  maxLength: 200,
                  autofillHints: const [AutofillHints.fullStreetAddress],
                  onChanged: _viewModel.setLine,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: l10n.addressPhoneLabel,
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 20,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  // the leading + of a phone number jumps to the end of the
                  // line in an Arabic screen unless the field is forced
                  textDirection: TextDirection.ltr,
                  onChanged: _viewModel.setPhone,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: l10n.addressLabelOptional,
                  controller: _labelController,
                  maxLength: 40,
                  onChanged: _viewModel.setLabel,
                ),
                const SizedBox(height: AppSpacing.md),
                // The four parts of the door (0156). Optional, and the reason
                // they exist is a failed delivery: a street line alone leaves
                // the rider at a building with no floor on it.
                Text(
                  l10n.addressDetailsTitle,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        label: l10n.addressFloorLabel,
                        controller: _floorController,
                        maxLength: 20,
                        onChanged: _viewModel.setFloor,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppTextField(
                        label: l10n.addressApartmentLabel,
                        controller: _apartmentController,
                        maxLength: 20,
                        onChanged: _viewModel.setApartment,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: l10n.addressLandmarkLabel,
                  controller: _landmarkController,
                  maxLength: 120,
                  onChanged: _viewModel.setLandmark,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: l10n.addressNoteLabel,
                  controller: _noteController,
                  maxLines: 2,
                  maxLength: 200,
                  onChanged: _viewModel.setNote,
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: l10n.chooseOnMap,
                  kind: AppButtonKind.secondary,
                  onPressed: _chooseOnMap,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: l10n.useMyLocation,
                  kind: AppButtonKind.secondary,
                  loading: _viewModel.locating,
                  onPressed: _useMyLocation,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_viewModel.fix != null)
                  Text(
                    l10n.locationFound,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (_viewModel.locationMissing)
                  Text(
                    l10n.locationUnavailable,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                // no point is a save that goes through, so it is said in the
                // ordinary colour next to the button it applies to, not as an
                // error the customer has to work out how to clear
                if (_viewModel.savesWithoutPoint) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.addressNoPointNote,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (_viewModel.failureCode != null) ...[
                  Text(
                    _failureText(l10n, _viewModel.failureCode!),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                AppButton(
                  label: l10n.addressSave,
                  loading: _viewModel.saving,
                  onPressed: _viewModel.canSave ? _viewModel.save : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The backend's code, said in the customer's language. An unknown code
  /// falls back to the generic line, never to server prose.
  String _failureText(CartLocalizations l10n, String code) => switch (code) {
    'add_address:invalid_line' => l10n.addressErrorInvalidLine,
    'add_address:invalid_phone' => l10n.addressErrorInvalidPhone,
    'add_address:invalid_location' => l10n.addressErrorInvalidLocation,
    'add_address:label_too_long' => l10n.addressErrorLabelTooLong,
    'add_address:details_too_long' => l10n.addressErrorDetailsTooLong,
    _ => l10n.addressSaveFailed,
  };
}
