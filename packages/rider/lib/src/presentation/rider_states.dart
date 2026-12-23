import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';
import '../domain/rider_account.dart';

/// The rider has no open deliveries. Normal: wait for the next one.
class RiderNoOrdersState extends StatelessWidget {
  const RiderNoOrdersState({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return AppEmptyState(
      title: l10n.riderHomeEmptyTitle,
      message: l10n.riderHomeEmptyMessage,
    );
  }
}

/// The support chat behind the not-a-rider notice, or null when this build has
/// no launcher or the dashboard configured no number. Null keeps sign out as
/// the notice's one action instead of drawing a button that opens nothing.
VoidCallback? riderSupportChat(RiderAccountServices? services) {
  final open = services?.onOpenLink;
  final link = services?.support.whatsappLink('');
  if (open == null || link == null) return null;
  return () => open(link);
}

/// The backend refused this account as a rider: rider mode is off for it. Not
/// the same as no orders, so it looks different (error art).
///
/// The way out is the team, not another account: the same person asks for
/// driver mode again from their Account screen and Ali decides. Sign out stays
/// the action only on a build with no support link to offer, because a button
/// that opens nothing is worse than the one action that always works.
class RiderNotARiderState extends StatelessWidget {
  const RiderNotARiderState({
    required this.onSignOut,
    this.onContactSupport,
    super.key,
  });

  final VoidCallback onSignOut;

  /// Opens a chat with support; null (no launcher, or no number configured in
  /// the dashboard) leaves sign out as the only action.
  final VoidCallback? onContactSupport;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    final contact = onContactSupport;
    return AppEmptyState(
      art: AppStateArt.error,
      title: l10n.riderAccessOff,
      message: l10n.riderNotARiderMessage,
      actionLabel: contact == null
          ? l10n.riderNotARiderAction
          : l10n.riderNotARiderContact,
      onAction: contact ?? onSignOut,
      primaryAction: true,
    );
  }
}

/// There is no session. A retry cannot fix this, so the one action is to sign
/// in again.
class RiderSignedOutState extends StatelessWidget {
  const RiderSignedOutState({required this.onReturnToLogin, super.key});

  /// Ends what is left of the session and opens the login screen: the same
  /// callback as sign out. The button is labelled "Sign in" because that is
  /// what the rider does next.
  final VoidCallback onReturnToLogin;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return AppEmptyState(
      art: AppStateArt.offline,
      title: l10n.riderSignedOutTitle,
      message: l10n.riderSignedOutMessage,
      actionLabel: l10n.riderSignedOutAction,
      onAction: onReturnToLogin,
      primaryAction: true,
    );
  }
}

/// A refresh failed and the list above it is older than it should be.
///
/// The shared banner, not a sentence of its own: the money tab, the history tab
/// and the account screen already draw [AppStaleBanner] for the same fact, and
/// the home said it in a bare red line with no icon and no live region. One
/// look for one state, and a reader hears it when it appears.
class RiderStaleBanner extends StatelessWidget {
  const RiderStaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: AppStaleBanner(message: l10n.riderStaleNotice),
    );
  }
}
