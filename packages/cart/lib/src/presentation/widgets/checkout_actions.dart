import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../checkout_failure_text.dart';

/// The bottom of checkout: what the cart is doing (re-reading the live menu or
/// the price), why the last placement was refused, the way out of a missing
/// address or an incomplete profile, and the Place order button carrying the
/// server's total.
///
/// The button is disabled whenever there is no total to charge: a failed price
/// read, a read in flight, or a cart whose lines moved. It never shows a number
/// the server has not agreed to.
class CheckoutActions extends StatelessWidget {
  const CheckoutActions({
    required this.totalPiasters,
    this.serverTotalPiasters,
    required this.placing,
    required this.refreshing,
    required this.linesChanged,
    required this.failed,
    required this.failureCode,
    required this.needsAddress,
    required this.needsProfile,
    required this.canFixProfile,
    required this.onPlaceOrder,
    required this.onAddAddress,
    required this.onOpenProfileGate,
    super.key,
  });

  /// The server's total in integer piasters; null when there is nothing to
  /// charge yet, and the button then waits.
  final int? totalPiasters;

  /// The server's own total when a refusal carried one (0366): the number the
  /// customer is told about, which is not the cart's guess.
  final int? serverTotalPiasters;

  /// A placement is in flight.
  final bool placing;

  /// The cart is re-reading the live menu or its price, so Place order waits
  /// for the numbers the server will charge.
  final bool refreshing;

  /// The last refresh changed the cart; the customer is told before ordering.
  final bool linesChanged;

  /// The last placement was refused.
  final bool failed;

  /// The backend's own refusal code, or null.
  final String? failureCode;

  /// No delivery address stored.
  final bool needsAddress;

  /// The profile is missing something (name, phone, address).
  final bool needsProfile;

  /// The build has a backend, so the address and profile screens can open.
  final bool canFixProfile;

  final VoidCallback onPlaceOrder;
  final VoidCallback onAddAddress;
  final VoidCallback onOpenProfileGate;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final small = Theme.of(context).textTheme.bodySmall;
    final total = totalPiasters;
    return Column(
      // the bar gives this slot its full height, so the column takes only what
      // its lines and button need
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (refreshing) ...[
          Text(
            l10n.cartCheckingAvailability,
            textAlign: TextAlign.center,
            style: small?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
        ] else if (linesChanged) ...[
          Text(
            l10n.cartLinesUpdated,
            textAlign: TextAlign.center,
            style: small?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (failed) ...[
          // a live region: the refusal appears above the button that was just
          // pressed, and a screen reader focused there does not re-read the
          // bar on its own, so the order looks sent
          Semantics(
            container: true,
            liveRegion: true,
            child: Text(
              checkoutFailureText(
                l10n,
                code: failureCode,
                needsAddress: needsAddress,
                // the number the server says, so a moved total names it
                serverTotalPiasters: serverTotalPiasters ?? totalPiasters,
                lang: Localizations.localeOf(context).languageCode,
              ),
              textAlign: TextAlign.center,
              style: small?.copyWith(color: AppColors.error),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // The profile gate also covers a missing address (it asks only for
        // what is missing), so when both flags are up only its button shows;
        // two identical buttons read as a bug.
        if (needsAddress && !needsProfile && canFixProfile) ...[
          AppButton(
            label: l10n.addressAddTitle,
            kind: AppButtonKind.secondary,
            onPressed: onAddAddress,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (needsProfile && canFixProfile) ...[
          AppButton(
            label: l10n.addressAddTitle,
            kind: AppButtonKind.secondary,
            onPressed: onOpenProfileGate,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppButton(
          label: total == null
              ? l10n.placeOrderPlain
              : l10n.placeOrder(
                  l10n.moneyAmount(
                    AppNumberFormat.egpFromPiasters(total, lang),
                    l10n.currencyEgp,
                  ),
                ),
          loading: placing,
          // no haptic here: the celebration beat is the placed screen,
          // which fires AppHaptic.success once when it appears
          onPressed: refreshing || total == null ? null : onPlaceOrder,
        ),
      ],
    );
  }
}
