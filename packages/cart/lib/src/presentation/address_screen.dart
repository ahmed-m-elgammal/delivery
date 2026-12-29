import 'dart:async';

import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import '../domain/address_autofill.dart';
import 'address_save_failure_text.dart';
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
    this.autofill,
    this.addressBook,
    this.viewModel,
    super.key,
  });

  final OrderPlacement placement;
  final LocationService locationService;

  /// How a point is named and where a correction is kept, or null on a build
  /// with the address autofill switched off.
  final AddressAutofill? autofill;

  /// The customer's saved addresses: a point that lands on a door they already
  /// described fills from that address instead of asking anyone.
  final AddressBook? addressBook;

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
        AddressViewModel(
          widget.placement,
          widget.locationService,
          autofill: widget.autofill,
          book: widget.addressBook,
        );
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

  /// Pops with the saved address, which is what checkout retries with, and
  /// puts a fill into the field whenever one arrives.
  ///
  /// The fill is applied here rather than after the tap's own await: the point
  /// is set before the lookup starts, so the customer can carry on typing while
  /// it runs and the street appears under their hands when the answer lands.
  void _onChanged() {
    final saved = _viewModel.saved;
    if (saved != null && mounted) {
      Navigator.of(context).pop(saved);
      return;
    }
    _syncFills();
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
    // not awaited: the pin is set now, and the line fills when it lands
    unawaited(_viewModel.setPin(chosen));
  }

  /// "Use my location", and then the street that point is on.
  ///
  /// The button's spinner covers the device fix only. The lookup runs on after
  /// it, and its answer arrives through the listener above, so nothing on this
  /// screen waits for a geocoder.
  void _useMyLocation() {
    unawaited(_viewModel.useMyLocation());
  }

  /// Puts what a fill produced into the field the customer sees.
  ///
  /// Only the line can arrive this way, and only when it was empty: the view
  /// model has already refused to fill over anything typed. The label is the
  /// customer's own name for the place (Home, Work), never a district.
  void _syncFills() {
    if (!mounted) return;
    final line = _viewModel.filledLine;
    if (line == null) return;
    _lineController.value = TextEditingValue(
      text: line,
      selection: TextSelection.collapsed(offset: line.length),
    );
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
                // The lookup ran and found the town but no street: said under
                // the field, so the customer knows to type the street rather
                // than wondering whether the button did anything.
                if (_viewModel.cityOnly) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.addressCityOnlyHint,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                // the line rule, under the line field, before the save can be
                // tapped: the customer should not have to press a dead button
                // to find out why it is dead
                if (_viewModel.saveGap == AddressSaveGap.line) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.addressErrorInvalidLine,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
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
                // the save is not available yet, and the form says what it is
                // waiting for, under the field it is about: a disabled button
                // with no words is the defect this whole screen set out to end
                if (_viewModel.saveGap == AddressSaveGap.phone) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    // the same words the form uses for a refused save: the
                    // rule is the same rule, only found before the round trip
                    l10n.addressErrorInvalidPhone,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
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

  /// The backend's code, said in the customer's language: every refusal 0175
  /// can send, in the same words the profile gate uses, and the form's own line
  /// for anything it cannot name.
  String _failureText(CartLocalizations l10n, String code) =>
      addressSaveFailureText(l10n, code: code);
}
