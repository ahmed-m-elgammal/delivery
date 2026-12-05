import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';
import '../domain/rider_order.dart';
import 'rider_deletion_screen.dart';
import 'rider_profile_footer.dart';
import 'rider_profile_header.dart';
import 'rider_profile_view_model.dart';
import 'rider_stacked_dialog.dart';
import 'rider_support_row.dart';

/// The rider's account: who he is, language, support, log out and the
/// deletion request. A pushed screen with a back arrow, read once on open.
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
    final services = widget.services;
    final locale = Localizations.localeOf(context).languageCode;
    return AppContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (_viewModel.stale) ...[
            AppStaleBanner(message: l10n.riderStaleNotice),
            const SizedBox(height: AppSpacing.md),
          ],
          RiderProfileHeader(profile: profile),
          const SizedBox(height: AppSpacing.lg),
          AppLanguageControl(
            title: l10n.riderLanguageSection,
            selectedCode: locale,
            onSelected: _pickLanguage,
            options: [
              AppLanguageOption(code: 'ar', label: l10n.riderLanguageArabic),
              AppLanguageOption(code: 'en', label: l10n.riderLanguageEnglish),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_viewModel.canCall)
            RiderSupportRow(
              icon: Icons.call_rounded,
              label: l10n.riderCallSupport,
              onTap: () => services.onCall!(_viewModel.support.phone!),
            ),
          if (_viewModel.canWhatsapp)
            RiderSupportRow(
              icon: Icons.chat_rounded,
              label: l10n.riderWhatsapp,
              onTap: () => services.onOpenLink!(
                Uri.https('wa.me', '/${_viewModel.support.whatsapp!}'),
              ),
            ),
          RiderProfileFooter(
            onLogOut: _logOut,
            onDelete: _delete,
            deletionRequested: profile.deletionRequested,
            versionLabel: services.versionLabel,
          ),
        ],
      ),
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
            RiderProfileStatus.loading => const _Skeleton(),
            RiderProfileStatus.ready => _ready(l10n, profile!),
          };
        },
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppSpacing.md),
    children: const [
      AppSkeletonLines(count: 3),
      SizedBox(height: AppSpacing.lg),
      AppSkeletonLines(count: 4),
    ],
  );
}
