import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/rider_localizations.dart';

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

/// The backend refused this account as a rider. Not the same as no orders:
/// this one means the account is wrong and someone has to be called. It looks
/// different (error art) and offers the way out: sign out and use another
/// account.
class RiderNotARiderState extends StatelessWidget {
  const RiderNotARiderState({required this.onSignOut, super.key});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return AppEmptyState(
      art: AppStateArt.error,
      title: l10n.riderNotARiderTitle,
      message: l10n.riderNotARiderMessage,
      actionLabel: l10n.riderNotARiderAction,
      onAction: onSignOut,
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
class RiderStaleBanner extends StatelessWidget {
  const RiderStaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = RiderLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Text(
        l10n.riderStaleNotice,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppColors.error),
      ),
    );
  }
}
