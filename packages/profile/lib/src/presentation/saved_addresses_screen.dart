import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/profile_localizations.dart';
import '../domain/address_repository.dart';
import 'address_write_failure_text.dart';
import 'saved_addresses_view_model.dart';
import 'widgets/address_tile.dart';

/// Saved addresses (profile wireframe): the customer's addresses, which one
/// orders use, and a way to remove one. New addresses are added at checkout.
class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({
    required this.repository,
    this.viewModel,
    super.key,
  });

  final AddressRepository repository;

  /// Test hook; null creates the real view model.
  final SavedAddressesViewModel? viewModel;

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  late final SavedAddressesViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        SavedAddressesViewModel(repository: widget.repository);
    _viewModel.addListener(_showFailure);
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_showFailure);
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  void _showFailure() {
    if (!_viewModel.actionFailed || !mounted) return;
    final l10n = ProfileLocalizations.of(context);
    final text = addressWriteFailureText(l10n, code: _viewModel.actionFailure);
    _viewModel.clearActionFailed();
    AppSnackBar.show(context, text, isError: true);
  }

  Future<void> _confirmDelete(String id) async {
    final l10n = ProfileLocalizations.of(context);
    final yes = await AppDialog.show<bool>(
      context,
      title: l10n.deleteTitle,
      body: l10n.deleteBody,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: Text(l10n.deleteAddress),
        ),
      ],
    );
    if (yes ?? false) await _viewModel.remove(id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ProfileLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(title: l10n.addressesTitle),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final addresses = _viewModel.addresses;
          if (_viewModel.failed) {
            return AppErrorState(
              message: l10n.loadError,
              onRetry: _viewModel.load,
            );
          }
          if (addresses == null) return const Center(child: AppSpinner());
          if (addresses.isEmpty) {
            return AppEmptyState(
              title: l10n.addressesEmptyTitle,
              message: l10n.addressesEmptyHint,
            );
          }
          return AppContentWidth(
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: addresses.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) => AddressTile(
                address: addresses[i],
                enabled: !_viewModel.busy,
                onMakeDefault: () => _viewModel.makeDefault(addresses[i].id),
                onDelete: () => _confirmDelete(addresses[i].id),
              ),
            ),
          );
        },
      ),
    );
  }
}
