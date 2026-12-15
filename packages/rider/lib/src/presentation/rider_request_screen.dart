import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_request.dart';
import 'rider_notice.dart';
import 'rider_request_view_model.dart';

/// Asks to become a rider, from the customer side of the app.
///
/// The screen only ever sends or takes back a request: driver mode is Ali's
/// decision in the admin dashboard (spec-v3.1:33 and :68), so nothing here can
/// turn it on. Each row the account can hold has its own screen, and the two
/// that may be asked again carry the button.
///
/// A request needs a phone number: Ali decides from the name, the email and the
/// phone, so the send button stays off and the screen says why until there is a
/// number to ring. [onAddPhone] opens the profile's phone field; null (a build
/// with no profile screen) leaves the notice without the way to fix it.
class RiderRequestScreen extends StatefulWidget {
  const RiderRequestScreen({
    required this.repository,
    this.onAddPhone,
    this.viewModel,
    super.key,
  });

  final RiderRequestRepository repository;
  final Future<void> Function()? onAddPhone;

  /// Test hook; null creates the real view model.
  final RiderRequestViewModel? viewModel;

  @override
  State<RiderRequestScreen> createState() => _RiderRequestScreenState();
}

class _RiderRequestScreenState extends State<RiderRequestScreen> {
  late final RiderRequestViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        RiderRequestViewModel(repository: widget.repository);
    _viewModel.addListener(_showFailure);
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_showFailure);
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  /// One sentence for a write that failed. A refusal the refreshed row already
  /// explains (the phone is gone, the row changed, the request is no longer
  /// there) stays quiet: the screen below has just said it better.
  void _showFailure() {
    if (!mounted || !_viewModel.hasFailure) return;
    final refusal = _viewModel.refusal;
    final l10n = RiderLocalizations.of(context);
    _viewModel.clearFailure();
    if (refusal != null && refusal != RiderRequestRefusalCode.notSignedIn) {
      return;
    }
    AppSnackBar.show(context, l10n.riderRequestSendFailed, isError: true);
  }

  Future<void> _addPhone() async {
    final add = widget.onAddPhone;
    if (add == null) return;
    await add();
    if (!mounted) return;
    await _viewModel.load();
  }

  Future<void> _confirmCancel() async {
    final l10n = RiderLocalizations.of(context);
    final yes = await AppDialog.show<bool>(
      context,
      title: l10n.riderRequestCancelTitle,
      body: l10n.riderRequestCancelBody,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.riderBackAction),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: Text(l10n.riderRequestCancel),
        ),
      ],
    );
    if (yes ?? false) await _viewModel.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Scaffold(
      appBar: AppAppBar(title: l10n.riderRequestRowTitle),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          if (_viewModel.failed) {
            return AppErrorState(
              message: l10n.riderRequestLoadError,
              detail: l10n.riderRequestLoadErrorHint,
              retryLabel: l10n.riderRetry,
              onRetry: _viewModel.load,
            );
          }
          final snapshot = _viewModel.snapshot;
          if (snapshot == null) return const Center(child: AppSpinner());
          return switch (snapshot.state) {
            RiderRequestState.none => _ask(context, l10n, snapshot),
            RiderRequestState.requested => _pending(context, l10n, snapshot),
            RiderRequestState.rejected => _decided(
              context,
              l10n,
              snapshot,
              title: l10n.riderRequestRejectedTitle,
              body: l10n.riderRequestRejectedBody,
              action: l10n.riderRequestAskAgain,
            ),
            RiderRequestState.revoked => _decided(
              context,
              l10n,
              snapshot,
              title: l10n.riderAccessOff,
              body: l10n.riderRequestRevokedBody,
              action: l10n.riderRequestAskBackOn,
            ),
            // An approved rider never reaches this screen: the Account row that
            // opens it is the rider row instead. The state is here for the one
            // way in, an approval landing while the screen is open.
            RiderRequestState.approved => AppEmptyState(
              art: AppStateArt.success,
              title: l10n.riderModeLabel,
              message: l10n.riderModeHint,
            ),
          };
        },
      ),
    );
  }

  /// The way in: what the work is, the number Ali would ring, and the button.
  Widget _ask(
    BuildContext context,
    RiderLocalizations l10n,
    RiderRequestSnapshot snapshot,
  ) {
    final theme = Theme.of(context);
    return AppContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(l10n.riderRequestRowHint, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          _bullet(theme.textTheme, l10n.riderRequestBulletCash),
          const SizedBox(height: AppSpacing.sm),
          _bullet(theme.textTheme, l10n.riderRequestBulletPick),
          const SizedBox(height: AppSpacing.sm),
          _bullet(theme.textTheme, l10n.riderRequestBulletShift),
          const SizedBox(height: AppSpacing.lg),
          if (!snapshot.hasPhone) ..._phoneNotice(l10n),
          AppButton(
            label: l10n.riderRequestSend,
            loading: _viewModel.sending,
            onPressed: snapshot.canSend && !_viewModel.busy
                ? _viewModel.send
                : null,
          ),
        ],
      ),
    );
  }

  /// Sent, waiting on Ali: what happens next, when it was sent, and the way to
  /// take it back.
  Widget _pending(
    BuildContext context,
    RiderLocalizations l10n,
    RiderRequestSnapshot snapshot,
  ) {
    final theme = Theme.of(context);
    final sent = snapshot.requestedAt;
    return AppContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(l10n.riderRequestPendingTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.riderRequestPendingBody, style: theme.textTheme.bodyLarge),
          if (sent != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.riderRequestSentOn(_day(sent)),
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: l10n.riderRequestCancel,
            kind: AppButtonKind.secondary,
            loading: _viewModel.cancelling,
            onPressed: _viewModel.busy ? null : _confirmCancel,
          ),
        ],
      ),
    );
  }

  /// A decided row: what Ali said, when, and the way to ask again.
  Widget _decided(
    BuildContext context,
    RiderLocalizations l10n,
    RiderRequestSnapshot snapshot, {
    required String title,
    required String body,
    required String action,
  }) {
    final theme = Theme.of(context);
    final decided = snapshot.decidedAt;
    return AppContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(body, style: theme.textTheme.bodyLarge),
          if (decided != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.riderRequestDecidedOn(_day(decided)),
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (!snapshot.hasPhone) ..._phoneNotice(l10n),
          AppButton(
            label: action,
            loading: _viewModel.sending,
            onPressed: snapshot.canSend && !_viewModel.busy
                ? _viewModel.send
                : null,
          ),
        ],
      ),
    );
  }

  /// The amber notice and the way to fix it, in front of the button it turns on.
  List<Widget> _phoneNotice(RiderLocalizations l10n) => [
    RiderNotice(message: l10n.riderRequestPhoneNeeded),
    if (widget.onAddPhone != null) ...[
      const SizedBox(height: AppSpacing.sm),
      AppButton(
        label: l10n.riderRequestAddPhone,
        kind: AppButtonKind.secondary,
        onPressed: _addPhone,
      ),
    ],
    const SizedBox(height: AppSpacing.lg),
  ];

  Widget _bullet(TextTheme theme, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(
        Icons.check_circle_rounded,
        size: AppIconSize.step,
        color: AppColors.success,
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: Text(text, style: theme.bodyLarge)),
    ],
  );

  /// A day as the shared formatter prints it, in the screen's language.
  String _day(DateTime at) =>
      AppDateFormat.dayMonth(at, Localizations.localeOf(context).languageCode);
}
