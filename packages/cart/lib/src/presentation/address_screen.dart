import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import 'address_view_model.dart';

/// The delivery address screen, reached from checkout when the customer has no
/// address to deliver to. The device gives the location (no map, no key) and
/// the backend saves it through `add_address`, which owns the point and which
/// address is the default.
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
    _viewModel.addListener(_onChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // a blank name still saves, under a default one; the localized word is
    // only available once the screen has its Localizations
    _viewModel.defaultLabel = CartLocalizations.of(context).addressDefaultLabel;
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    _lineController.dispose();
    _phoneController.dispose();
    _labelController.dispose();
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// Pops with the saved address, which is what checkout retries with.
  void _onChanged() {
    final saved = _viewModel.saved;
    if (saved != null && mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppAppBar(title: l10n.addressTitle),
      body: SafeArea(
        child: AppContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppTextField(
                label: l10n.addressLineLabel,
                controller: _lineController,
                maxLines: 2,
                maxLength: 200,
                onChanged: _viewModel.setLine,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                label: l10n.addressPhoneLabel,
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 20,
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
              AppButton(
                label: l10n.useMyLocation,
                kind: AppButtonKind.secondary,
                loading: _viewModel.locating,
                onPressed: _viewModel.useMyLocation,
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
                  style: textTheme.bodySmall?.copyWith(color: AppColors.error),
                ),
              const SizedBox(height: AppSpacing.md),
              if (_viewModel.failureCode != null) ...[
                Text(
                  _failureText(l10n, _viewModel.failureCode!),
                  style: textTheme.bodySmall?.copyWith(color: AppColors.error),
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
    );
  }

  /// The backend's code, said in the customer's language. An unknown code
  /// falls back to the generic line, never to server prose.
  String _failureText(CartLocalizations l10n, String code) => switch (code) {
    'add_address:invalid_line' => l10n.addressErrorInvalidLine,
    'add_address:invalid_phone' => l10n.addressErrorInvalidPhone,
    'add_address:invalid_location' => l10n.addressErrorInvalidLocation,
    'add_address:label_too_long' => l10n.addressErrorLabelTooLong,
    _ => l10n.addressSaveFailed,
  };
}
