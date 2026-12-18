import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/settings_localizations.dart';
import '../domain/settings_repository.dart';
import 'profile_edit_view_model.dart';

/// Edits the customer's name and phone from the Profile tab (Ali 52872670), so
/// fixing a name no longer means starting an order. It saves through the same
/// `save_profile` (0039) the checkout gate uses, and pops with true once the
/// server took the save.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({
    required this.repository,
    this.viewModel,
    super.key,
  });

  /// The settings seam from the composition root (single-instance rule).
  final SettingsRepository repository;

  /// Test hook; null creates the real view model.
  final ProfileEditViewModel? viewModel;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final ProfileEditViewModel _viewModel;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ?? ProfileEditViewModel(repository: widget.repository);
    _viewModel.addListener(_onChanged);
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    _nameController.dispose();
    _phoneController.dispose();
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// Pops with true once the save landed, and keeps the fields showing what the
  /// view model holds, because the load fills them after the first frame.
  void _onChanged() {
    if (_viewModel.saved) {
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    if (_nameController.text != _viewModel.name) {
      _nameController.text = _viewModel.name;
    }
    if (_phoneController.text != _viewModel.phone) {
      _phoneController.text = _viewModel.phone;
    }
  }

  /// The disabled save button's own explanation, in the customer's language.
  String _blockReason(SettingsLocalizations l10n, ProfileEditBlock block) =>
      switch (block) {
        ProfileEditBlock.name => l10n.profileNameRequired,
        ProfileEditBlock.phone => l10n.profilePhoneRequired,
      };

  /// The backend's own code as a line the customer can act on, never server
  /// prose.
  String _failureText(SettingsLocalizations l10n, String code) =>
      switch (code) {
        'save_profile:invalid_phone' => l10n.profilePhoneInvalid,
        'save_profile:invalid_name' => l10n.profileNameInvalid,
        _ => l10n.profileSaveFailed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = SettingsLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppAppBar(title: l10n.editProfileTitle),
      body: SafeArea(
        child: AppContentWidth(
          child: AnimatedBuilder(
            animation: _viewModel,
            builder: (context, _) {
              if (_viewModel.failed) {
                return AppErrorState(
                  message: l10n.profileLoadFailed,
                  onRetry: _viewModel.load,
                );
              }
              if (_viewModel.loading) return const Center(child: AppSpinner());
              final code = _viewModel.failureCode;
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  AppTextField(
                    label: l10n.profileNameField,
                    controller: _nameController,
                    maxLength: 80,
                    autofillHints: const [AutofillHints.name],
                    onChanged: _viewModel.setName,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    label: l10n.profilePhoneField,
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    maxLength: 20,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    textDirection: TextDirection.ltr,
                    onChanged: _viewModel.setPhone,
                  ),
                  if (code != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _failureText(l10n, code),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.profileSaveAction,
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
              );
            },
          ),
        ),
      ),
    );
  }
}
