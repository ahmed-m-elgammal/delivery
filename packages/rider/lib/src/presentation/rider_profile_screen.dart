import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_order.dart';
import 'rider_deletion_screen.dart';
import 'rider_profile_body.dart';
import 'rider_profile_view_model.dart';
import 'rider_skeleton.dart';
import 'rider_stacked_dialog.dart';

/// The rider's account: who he is, the language the app speaks, the way to
/// support, and the two things that end a session. A pushed screen with a back
/// arrow, read once on open.
///
/// The page is a stack of titled sections rather than a row of boxes: the
/// person first, then the settings that belong to the person, then the session.
/// A rider opening it has one question, "is this me, and how do I reach
/// someone", and both answers are in the first screenful in either language.
class RiderProfileScreen extends StatefulWidget {
  const RiderProfileScreen({
    required this.services,
    required this.orders,
    required this.onSignOut,
    super.key,
  });

  final RiderAccountServices services;

  /// Read at log out to ask the one "unfinished" question again.
  final RiderOrdersRepository orders;

  /// Ends the session and opens login. Called without popping first: the
  /// composition root replaces the whole stack.
  final VoidCallback onSignOut;

  @override
  State<RiderProfileScreen> createState() => _RiderProfileScreenState();
}

class _RiderProfileScreenState extends State<RiderProfileScreen> {
  late final RiderProfileViewModel _viewModel = RiderProfileViewModel(
    services: widget.services,
    orders: widget.orders,
  );

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _pickLanguage(String code) async {
    try {
      await widget.services.onLanguageSelected(code);
    } on Object {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        RiderLocalizations.of(context).riderWriteFailed,
        isError: true,
      );
    }
  }

  Future<void> _logOut() async {
    final l10n = RiderLocalizations.of(context);
    final unfinished = await _viewModel.hasUnfinished();
    if (!mounted) return;
    if (unfinished ?? false) {
      final why = _viewModel.canCall
          ? l10n.riderUnfinishedHidden
          : l10n.riderUnfinishedHiddenNoSupport;
      await showRiderNoticeDialog(
        context,
        l10n.riderLogOutBlocked,
        extra: _viewModel.unfinishedIsHidden ? why : null,
      );
      return;
    }
    final stay = await showRiderStackedDialog(
      context,
      title: l10n.riderLogOutTitle,
      body: l10n.riderLogOutBody,
      primaryLabel: l10n.riderLogOutStay,
      secondaryLabel: l10n.riderLogOutConfirm,
    );
    if (stay == false) widget.onSignOut();
  }

  Future<void> _delete() async {
    final sent = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (_) => RiderDeletionScreen(
          account: widget.services.account,
          phone: _viewModel.profile?.cleanPhone,
          canCallSupport: _viewModel.canCall,
        ),
      ),
    );
    if (sent ?? false) await _viewModel.load();
  }

  Widget _ready(RiderLocalizations l10n, RiderProfile profile) {
    final vm = _viewModel;
    final services = widget.services;
    return RiderProfileBody(
      profile: profile,
      locale: Localizations.localeOf(context).languageCode,
      stale: vm.stale,
      support: vm.support,
      canCall: vm.canCall,
      canWhatsapp: vm.canWhatsapp,
      versionLabel: services.versionLabel,
      notifications: services.notifications,
      onPickLanguage: _pickLanguage,
      onCall: () => services.onCall!(vm.support.phone!),
      onWhatsApp: () =>
          services.onOpenLink!(Uri.https('wa.me', '/${vm.support.whatsapp!}')),
      onLogOut: _logOut,
      onDelete: _delete,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(title: l10n.riderProfileTitle),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final profile = _viewModel.profile;
          return switch (_viewModel.status) {
            RiderProfileStatus.error => AppEmptyState(
              art: AppStateArt.error,
              title: l10n.riderAccountLoadError,
              actionLabel: l10n.riderTryAgain,
              onAction: _viewModel.retry,
              primaryAction: true,
            ),
            RiderProfileStatus.loading => const RiderSkeleton(
              firstLines: 3,
              gap: AppSpacing.lg,
            ),
            RiderProfileStatus.ready => _ready(l10n, profile!),
          };
        },
      ),
    );
  }
}
