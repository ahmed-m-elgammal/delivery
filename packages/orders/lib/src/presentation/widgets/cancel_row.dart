import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/cancel_refusal.dart';

/// Cancel row (rules-v1 6.1, 6.4). Open: the promise and a real button.
/// Closed: the reason alone, with no action name, so a closed cancel never
/// reads as a control that is missing or broken.
///
/// There is no countdown here any more. An order is cancellable until a shop
/// accepts it (0363), so the row promises that moment instead of a number of
/// minutes, and the closed state says who closed it rather than that a clock
/// did.
class CancelRow extends StatelessWidget {
  const CancelRow({
    required this.available,
    required this.cancelling,
    required this.failed,
    required this.riderHasIt,
    required this.refusal,
    required this.onCancel,
    super.key,
  });

  final bool available;

  /// A cancel call is in flight. The button keeps its place and shows its
  /// spinner, so the card does not flip to the closed state mid-request.
  final bool cancelling;

  /// The last cancel call failed: show the inline error.
  final bool failed;

  /// A rider is carrying the food. That, not a shop's acceptance, is what
  /// closed the cancel here, and the row must name the true reason: telling a
  /// customer the shop has the order while the bag is on a bike is a lie about
  /// their own order (0363).
  final bool riderHasIt;

  /// The server's answer when it refused the last cancel. A refusal that names
  /// a reason closes the row on that reason: after a shop has taken the order,
  /// offering the button again is offering a tap that can only fail, and
  /// "try again" is advice that cannot work.
  final CancelRefusal? refusal;

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    // Closed: the reason leads and the action is not named at all. A grey
    // card titled "Cancel order" with nothing to tap is what made a state
    // restriction look like a missing feature.
    if (!available && !cancelling) {
      return AppCard(
        child: Text(
          _closedReason(l10n),
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.cancelFreeUntilAccepted,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (failed) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.cancelFailed,
              style: textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          // The one control: the same filled button the rest of the app uses,
          // not a tap target hidden inside a card.
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: l10n.cancelOrder,
              loading: cancelling,
              onPressed: onCancel,
            ),
          ),
        ],
      ),
    );
  }

  /// Why the cancel is closed, in the words for that reason. The server's own
  /// refusal outranks what the screen can infer from the parts: when it has
  /// answered, that answer is the truth.
  String _closedReason(OrdersLocalizations l10n) => switch (refusal) {
    CancelRefusal.shopAccepted => l10n.cancelUnavailable,
    CancelRefusal.withRider => l10n.cancelUnavailableOnItsWay,
    _ => riderHasIt ? l10n.cancelUnavailableOnItsWay : l10n.cancelUnavailable,
  };
}
