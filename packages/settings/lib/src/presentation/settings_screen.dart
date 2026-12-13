import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/settings_localizations.dart';
import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';
import 'settings_view_model.dart';
import 'widgets/settings_row.dart';
import 'widgets/settings_section.dart';

/// Settings screen (tasks 1.19): language, order-update notifications,
/// account, legal, sign out and delete account. Light-only, so no theme row
/// (Ali 52079461). The composition root owns the app locale and the
/// navigation after sign out or deletion, through the callbacks.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.repository,
    required this.onLanguageChanged,
    required this.onSignedOut,
    required this.onAccountDeleted,
    this.onSignIn,
    this.onOrderHistory,
    this.onSavedAddresses,
    this.onEditProfile,
    this.onOpenTerms,
    this.onOpenPrivacy,
    this.extraAccountRows = const [],
    this.embedded = false,
    this.viewModel,
    super.key,
  });

  /// The settings seam from the composition root (single-instance rule).
  final SettingsRepository repository;

  /// Applies the new app locale, after the repository saved it.
  final void Function(String languageCode) onLanguageChanged;
  final VoidCallback onSignedOut;
  final VoidCallback onAccountDeleted;

  /// Opens sign-in for a guest (the same seam the home screen takes).
  /// Null hides the guest's Sign in action.
  final VoidCallback? onSignIn;

  /// Opens the customer's orders. Null hides the Order history row.
  final VoidCallback? onOrderHistory;

  /// Opens the saved addresses. Null hides the row.
  final VoidCallback? onSavedAddresses;

  /// Opens the editor for the customer's name and phone. Null hides the row.
  /// It answers whether the profile was saved, so the account row above it is
  /// re-read only when something changed.
  final Future<bool?> Function()? onEditProfile;

  /// Opens the bundled Terms of Service. Null hides the row.
  ///
  /// The documents live in the legal module, which this screen does not
  /// depend on: the composition root opens them the same way the login footer
  /// does (App Store review 1: a signed-in customer has to be able to find
  /// the policy without signing out first).
  final VoidCallback? onOpenTerms;

  /// Opens the bundled Privacy Policy. Null hides the row.
  final VoidCallback? onOpenPrivacy;

  /// Rows the app adds to the Account section, above sign out. Empty on every
  /// build that has nothing to add: the rider module's mode row is the first
  /// one, and it exists only for an approved rider (a rider who can open the
  /// rider app).
  final List<Widget> extraAccountRows;

  /// True when the screen is the Profile tab: it then reads Profile, not
  /// Settings.
  final bool embedded;

  /// Test hook; null creates the real view model.
  final SettingsViewModel? viewModel;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsViewModel _viewModel;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ?? SettingsViewModel(repository: widget.repository);
    _viewModel.addListener(_showFailure);
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_showFailure);
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  void _showFailure() {
    if (!_viewModel.actionFailed || !mounted) return;
    _viewModel.clearActionFailed();
    AppSnackBar.show(
      context,
      SettingsLocalizations.of(context).actionFailed,
      isError: true,
    );
  }

  Future<void> _pickLanguage(String code) async {
    if (await _viewModel.setLanguage(code)) widget.onLanguageChanged(code);
  }

  Future<bool> _confirm(
    String title,
    String body,
    String yes, {
    bool destructive = false,
  }) async {
    final l10n = SettingsLocalizations.of(context);
    final confirmed = await AppDialog.show<bool>(
      context,
      title: title,
      body: body,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.confirmCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: AppColors.error)
              : null,
          child: Text(yes),
        ),
      ],
    );
    return confirmed ?? false;
  }

  /// The editor closes itself after saving; the account row then shows what the
  /// server stored.
  Future<void> _editProfile() async {
    final saved = await widget.onEditProfile?.call();
    if ((saved ?? false) && mounted) await _viewModel.load();
  }

  Future<void> _signOut(SettingsLocalizations l10n) async {
    final yes = await _confirm(
      l10n.signOutConfirmTitle,
      l10n.signOutConfirmBody,
      l10n.signOutLabel,
    );
    if (yes && await _viewModel.signOut()) widget.onSignedOut();
  }

  Future<void> _delete(SettingsLocalizations l10n) async {
    final yes = await _confirm(
      l10n.deleteConfirmTitle,
      l10n.deleteConfirmBody,
      l10n.deleteAccountLabel,
      destructive: true,
    );
    if (yes && await _viewModel.deleteAccount()) widget.onAccountDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SettingsLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(
        title: widget.embedded ? l10n.profileTitle : l10n.settingsTitle,
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final data = _viewModel.data;
          if (_viewModel.failed) {
            return AppErrorState(
              message: l10n.loadError,
              onRetry: _viewModel.load,
            );
          }
          if (data == null) return const Center(child: AppSpinner());
          return AppContentWidth(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: _sections(l10n, data),
            ),
          );
        },
      ),
    );
  }

  /// The language the app is actually rendering in. The checkmark follows it,
  /// not the saved value alone: the two can disagree (nothing saved yet, or a
  /// launch that has not applied a choice), and a checkmark on a language the
  /// screen is not speaking is a claim the user cannot undo by tapping that
  /// row. The saved value is the fallback for a code this screen does not offer.
  String _current(SettingsData data) {
    final resolved = Localizations.localeOf(context).languageCode;
    return resolved == 'ar' || resolved == 'en' ? resolved : data.languageCode;
  }

  Widget _check(SettingsData data, String code) => _current(data) == code
      ? const Icon(Icons.check_rounded, color: AppColors.primary)
      : const SizedBox.shrink();

  List<Widget> _sections(SettingsLocalizations l10n, SettingsData data) {
    final busy = _viewModel.busy;
    const gap = SizedBox(height: AppSpacing.lg);
    return [
      SettingsSection(
        title: l10n.languageSection,
        rows: [
          SettingsRow(
            title: l10n.languageEnglish,
            trailing: _check(data, 'en'),
            onTap: busy ? null : () => _pickLanguage('en'),
          ),
          SettingsRow(
            title: l10n.languageArabic,
            trailing: _check(data, 'ar'),
            onTap: busy ? null : () => _pickLanguage('ar'),
          ),
        ],
      ),
      gap,
      SettingsSection(
        title: l10n.notificationsSection,
        rows: [
          SettingsRow(
            title: l10n.notificationsLabel,
            hint: _viewModel.notificationsBlocked
                ? l10n.notificationsBlockedHint
                : l10n.notificationsHint,
            trailing: Switch(
              value: data.notificationsEnabled,
              onChanged: busy
                  ? null
                  : (value) => _viewModel.setNotifications(enabled: value),
            ),
          ),
        ],
      ),
      gap,
      SettingsSection(
        title: l10n.accountSection,
        rows: [
          SettingsRow(
            title: data.accountName ?? l10n.guestAccount,
            hint: data.accountContact,
            hintLtr: true,
            trailing: data.isGuest && widget.onSignIn != null
                ? AppButton(
                    label: l10n.signInLabel,
                    kind: AppButtonKind.secondary,
                    onPressed: widget.onSignIn,
                  )
                : null,
          ),
          if (!data.isGuest && widget.onEditProfile != null)
            SettingsRow(
              title: l10n.editProfileLabel,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: busy ? null : _editProfile,
            ),
          if (!data.isGuest && widget.onSavedAddresses != null)
            SettingsRow(
              title: l10n.savedAddressesLabel,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: widget.onSavedAddresses,
            ),
          if (!data.isGuest && widget.onOrderHistory != null)
            SettingsRow(
              title: l10n.orderHistoryLabel,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: widget.onOrderHistory,
            ),
          ...widget.extraAccountRows,
          if (!data.isGuest) ...[
            SettingsRow(
              title: l10n.signOutLabel,
              onTap: busy ? null : () => _signOut(l10n),
            ),
            SettingsRow(
              title: l10n.deleteAccountLabel,
              hint: l10n.deleteAccountHint,
              destructive: true,
              onTap: busy ? null : () => _delete(l10n),
            ),
          ],
        ],
      ),
      // Its own section, for a guest as much as for a customer: the policy is
      // about the app, not about the account, and a reviewer who is signed in
      // must find it here rather than only on the login screen.
      if (widget.onOpenTerms != null || widget.onOpenPrivacy != null) ...[
        gap,
        SettingsSection(
          title: l10n.legalSection,
          rows: [
            if (widget.onOpenTerms != null)
              SettingsRow(
                title: l10n.termsLabel,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: widget.onOpenTerms,
              ),
            if (widget.onOpenPrivacy != null)
              SettingsRow(
                title: l10n.privacyLabel,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: widget.onOpenPrivacy,
              ),
          ],
        ),
      ],
    ];
  }
}
