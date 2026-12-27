import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/settings_localizations.dart';
import '../domain/last_order_info.dart';
import '../domain/settings_data.dart';
import '../domain/settings_repository.dart';
import 'last_order_label.dart';
import 'settings_view_model.dart';
import 'widgets/settings_account_header.dart';
import 'widgets/settings_account_section.dart';
import 'widgets/settings_footer.dart';
import 'widgets/settings_icon_badge.dart';
import 'widgets/settings_row.dart';
import 'widgets/settings_section.dart';

/// Settings screen (tasks 1.19): account, language, order-update
/// notifications, legal, sign out and delete account. Light-only, so no theme
/// row (Ali 52079461). The composition root owns the app locale and the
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
    this.lastOrder,
    this.appVersion,
    this.extraAccountRows = const [],
    this.embedded = false,
    this.viewModel,
    this.now,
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

  /// Opens the bundled Terms of Service. Null hides the footer link.
  ///
  /// The documents live in the legal module, which this screen does not
  /// depend on: the composition root opens them the same way the login footer
  /// does (App Store review 1: a signed-in customer has to be able to find
  /// the policy without signing out first).
  final VoidCallback? onOpenTerms;

  /// Opens the bundled Privacy Policy. Null hides the footer link.
  final VoidCallback? onOpenPrivacy;

  /// The customer's newest past order, for the Order history subtitle. Null
  /// draws the row with no subtitle at all, which is what a screen whose
  /// composition root does not read orders gets: this screen does not depend
  /// on the orders module, so the date is handed down (the same seam as
  /// [onOrderHistory]).
  final LastOrderInfo? lastOrder;

  /// The app's version, printed under the footer links. Null draws no version
  /// line.
  final String? appVersion;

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

  /// Test hook for the Order history subtitle's clock; null reads the device
  /// clock.
  final DateTime Function()? now;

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
      backgroundColor: AppColors.neutralBackground,
      appBar: AppAppBar(
        title: widget.embedded ? l10n.profileTitle : l10n.settingsTitle,
        // no crimson wash over the bar when the list scrolls under it: on
        // this screen the crimson belongs to the toggle
        surfaceTintColor: Colors.transparent,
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
      ? const Icon(Icons.check_rounded, color: AppColors.textPrimary)
      : const SizedBox.shrink();

  /// "Last order: 3 days ago" under Order history, when the composition root
  /// knows the date. A customer with no orders says so; an unknown date (the
  /// read did not finish or is not wired) draws no subtitle at all, because
  /// the screen will not claim something it does not know.
  String? _orderSubtitle(SettingsLocalizations l10n) {
    final lastOrder = widget.lastOrder;
    if (lastOrder == null) return null;
    final placedOn = lastOrder.placedOn;
    if (placedOn == null) return l10n.lastOrderNone;
    final now = widget.now?.call() ?? DateTime.now();
    return lastOrderLabel(l10n, placedOn, now: now);
  }

  List<Widget> _sections(SettingsLocalizations l10n, SettingsData data) {
    final busy = _viewModel.busy;
    const gap = SizedBox(height: AppSpacing.lg);
    final isCustomer = !data.isGuest;
    return [
      SettingsAccountHeader(
        name: data.accountName ?? l10n.guestAccount,
        contact: data.accountContact,
        onSignIn: data.isGuest ? widget.onSignIn : null,
      ),
      if (isCustomer) ...[
        gap,
        SettingsAccountSection(
          orderSubtitle: _orderSubtitle(l10n),
          onOrderHistory: widget.onOrderHistory,
          onSavedAddresses: widget.onSavedAddresses,
          onEditProfile: widget.onEditProfile == null ? null : _editProfile,
          onSignOut: () => _signOut(l10n),
          extraRows: widget.extraAccountRows,
          busy: busy,
        ),
      ],
      gap,
      SettingsSection(
        title: l10n.notificationsSection,
        rows: [
          SettingsRow(
            leading: const SettingsIconBadge(
              icon: Icons.notifications_active_rounded,
            ),
            title: l10n.notificationsLabel,
            hint: _viewModel.notificationsBlocked
                ? l10n.notificationsBlockedHint
                : l10n.notificationsHint,
            trailing: AppSwitch(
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
        title: l10n.languageSection,
        rows: [
          SettingsRow(
            leading: const SettingsIconBadge(icon: Icons.translate_rounded),
            title: l10n.languageEnglish,
            trailing: _check(data, 'en'),
            onTap: busy ? null : () => _pickLanguage('en'),
          ),
          SettingsRow(
            leading: const SettingsIconBadge(icon: Icons.translate_rounded),
            title: l10n.languageArabic,
            trailing: _check(data, 'ar'),
            onTap: busy ? null : () => _pickLanguage('ar'),
          ),
        ],
      ),
      // Delete account lives alone at the bottom, past the ordinary rows, in
      // the destructive red (Ali 123035249): it is not one more thing in the
      // account list.
      if (isCustomer) ...[
        gap,
        SettingsSection(
          rows: [
            SettingsRow(
              leading: const SettingsIconBadge(
                icon: Icons.delete_forever_rounded,
                tint: AppColors.errorSoft,
                iconColor: AppColors.error,
              ),
              title: l10n.deleteAccountLabel,
              destructive: true,
              onTap: busy ? null : () => _delete(l10n),
            ),
          ],
        ),
      ],
      gap,
      SettingsFooter(
        onOpenTerms: widget.onOpenTerms,
        onOpenPrivacy: widget.onOpenPrivacy,
        version: widget.appVersion,
      ),
    ];
  }
}
