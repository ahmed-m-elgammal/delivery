import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../checkout_failure_text.dart';

/// The bottom of checkout: what the cart is doing (re-reading the live menu),
/// why the last placement was refused, the way out of a missing address or an
/// incomplete profile, and the Place order button itself.
///
/// Split out of the screen so the screen stays a layout and this stays the one
/// place that decides which line and which button the customer sees.
class CheckoutActions extends StatelessWidget {
  const CheckoutActions({
    required this.totalPiasters,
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

  /// Grand total in integer piasters; the button shows it.
  final int totalPiasters;

  /// A placement is in flight.
  final bool placing;

  /// The cart is re-reading the live menu, so Place order waits for the prices
  /// the server will charge.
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
    return Column(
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
          Text(
            checkoutFailureText(
              l10n,
              code: failureCode,
              needsAddress: needsAddress,
            ),
            textAlign: TextAlign.center,
            style: small?.copyWith(color: AppColors.error),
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
          label: l10n.placeOrder(
            l10n.moneyAmount(
              AppNumberFormat.egpFromPiasters(totalPiasters, lang),
              l10n.currencyEgp,
            ),
          ),
          loading: placing,
          // no haptic here: the celebration beat is the placed screen,
          // which fires AppHaptic.success once when it appears
          onPressed: refreshing ? null : onPlaceOrder,
        ),
      ],
    );
  }
}
