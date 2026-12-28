import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import 'profile_gate_failure_text.dart';
import 'profile_gate_view_model.dart';

/// The complete-profile gate (0039): reached from checkout when the order would
/// fail for missing profile data, it asks only for what is missing and returns
/// to the cart with the order ready to place.
class ProfileGateScreen extends StatefulWidget {
  const ProfileGateScreen({
    required this.placement,
    required this.locationService,
    this.viewModel,
    super.key,
  });

  final OrderPlacement placement;
  final LocationService locationService;

  /// Test hook; null creates the real view model.
  final ProfileGateViewModel? viewModel;

  @override
  State<ProfileGateScreen> createState() => _ProfileGateScreenState();
}

class _ProfileGateScreenState extends State<ProfileGateScreen> {
  late final ProfileGateViewModel _viewModel;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _lineController;
  late final TextEditingController _labelController;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        ProfileGateViewModel(widget.placement, widget.locationService);
    _nameController = TextEditingController(text: _viewModel.name);
    _phoneController = TextEditingController(text: _viewModel.phone);
    _lineController = TextEditingController(text: _viewModel.line);
    _labelController = TextEditingController(text: _viewModel.label);
    _viewModel.addListener(_onChanged);
    _viewModel.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewModel.defaultLabel = CartLocalizations.of(context).addressDefaultLabel;
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _lineController.dispose();
    _labelController.dispose();
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// Pops once nothing is missing: checkout retries the placement.
  void _onChanged() {
    if (_viewModel.done && mounted) Navigator.of(context).pop(true);
  }

  /// A profile field that is already saved stays on screen, filled and
  /// disabled, so the customer can read what was stored instead of being asked
  /// for it again or seeing it vanish.
  bool _keepsProfileField(String value) =>
      _viewModel.profileSaved && value.trim().isNotEmpty;

  /// The disabled save button's own explanation, in the customer's language.
  String _blockReason(CartLocalizations l10n, ProfileGateBlock block) =>
      switch (block) {
        ProfileGateBlock.name => l10n.profileNeedsName,
        ProfileGateBlock.phone => l10n.profileNeedsPhone,
        ProfileGateBlock.addressLine => l10n.profileNeedsAddress,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppAppBar(title: l10n.profileTitle),
      body: SafeArea(
        child: AppContentWidth(
          child: AnimatedBuilder(
            animation: _viewModel,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (_viewModel.needsName || _keepsProfileField(_viewModel.name)) ...[
                  AppTextField(
                    label: l10n.profileNameLabel,
                    controller: _nameController,
                    maxLength: 80,
                    autofillHints: const [AutofillHints.name],
                    // saved already: shown, not asked for again
                    enabled: !_viewModel.profileSaved,
                    onChanged: _viewModel.setName,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_viewModel.asksPhone || _keepsProfileField(_viewModel.phone)) ...[
                  AppTextField(
                    label: l10n.addressPhoneLabel,
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    maxLength: 20,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    // the leading + of a phone number jumps to the end of the
                    // line in an Arabic screen unless the field is forced
                    textDirection: TextDirection.ltr,
                    // a number that is only being read is locked; one the
                    // address still needs stays editable, because a locked
                    // field the server refuses is a wall
                    enabled: !_viewModel.phoneIsLocked,
                    onChanged: _viewModel.setPhone,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_viewModel.needsAddress) ...[
                  AppTextField(
                    label: l10n.addressLineLabel,
                    controller: _lineController,
                    maxLines: 2,
                    maxLength: 200,
                    autofillHints: const [AutofillHints.fullStreetAddress],
                    onChanged: _viewModel.setLine,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.addressLocationHint,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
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
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  // the save goes through without a point (0175), so the note
                  // says what that means rather than reading as a refusal
                  if (_viewModel.savesWithoutPoint) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.addressNoPointNote,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
                if (_viewModel.failureCode != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  // the refusal lands under a form the customer just left, so
                  // it has to say itself that it arrived
                  Semantics(
                    container: true,
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // the save is two calls: when the address half was
                        // refused the profile half is stored, and saying
                        // "nothing saved" over a form that is half stored is
                        // what sent customers round the same loop
                        if (_viewModel.profileSaved) ...[
                          Text(
                            l10n.profileHalfSaved,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                        Text(
                          profileGateFailureText(
                            l10n,
                            code: _viewModel.failureCode,
                          ),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: l10n.profileSave,
                  loading: _viewModel.saving,
                  onPressed: _viewModel.canSave ? _viewModel.save : null,
                ),
                if (_viewModel.block != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _blockReason(l10n, _viewModel.block!),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
