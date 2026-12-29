import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../../domain/prep_close_in_cart.dart';
import '../cart_view_model.dart';
import 'cancel_window_note.dart';
import 'order_summary_card.dart';
import 'payment_method_section.dart';
import 'promo_code_card.dart';

/// Step 3 of the checkout: what the customer pays, and the one button that
/// places the order.
///
/// This step is the confirmation, so it carries the thing being confirmed: the
/// address and the time at the top, tappable back to step 2, then the way it is
/// paid, the code, the words the customer asked the shop for, the numbers the
/// server will charge and the cancel promise. The bag itself is not repeated
/// here - it is step 1, and repeating it would push the button below a screen of
/// scrolling.
class CheckoutPaymentStep extends StatelessWidget {
  const CheckoutPaymentStep({
    required this.viewModel,
    required this.promoController,
    required this.onEditAddress,
    this.now,
    super.key,
  });

  final CartViewModel viewModel;

  /// The code the customer is typing; the screen owns it so a placed order can
  /// clear it.
  final TextEditingController promoController;

  /// Back to step 2, where the address and the time are chosen.
  final VoidCallback onEditAddress;

  /// The clock the prep-versus-closing line counts from; tests pin it, and a
  /// cart with nothing to say never reads it.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    return Builder(
      builder: (context) {
        final summary = viewModel.summary;
        final address = viewModel.selectedAddress;
        final slot = viewModel.schedule.slot;
        // the last screen before he pays has to show him what he asked the shop
        // for: the note survives every step, and a request he cannot see is a
        // request he cannot check. Nothing when he wrote nothing, rather than an
        // empty row that reads like a missing value.
        final note = viewModel.note.trim();
        // the kitchen that cannot finish before it shuts says so here, beside
        // the time this order is for, and the order still goes through
        final prepPastClose = prepPastCloseIn(
          viewModel.parts,
          now ?? DateTime.now(),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              onTap: onEditAddress,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _RecapRow(
                    label: viewModel.pickup
                        ? l10n.pickupPointLabel
                        : l10n.deliverTo,
                    // no address yet: the row says what to do, not the
                    // sentence that explains why the button waits - that
                    // reads as if it were the address
                    value: viewModel.pickup
                        ? l10n.fulfilmentPickup
                        : address?.line ?? l10n.addNewAddress,
                    // the customer's own word for the place, when they gave one
                    detail: viewModel.pickup ? null : address?.label,
                  ),
                  if (!viewModel.pickup)
                    _RecapRow(
                      label: l10n.scheduleTitle,
                      value: slot == null
                          ? l10n.scheduleNow
                          : l10n.scheduleBy(
                              AppDateFormat.time(slot.toLocal(), lang),
                            ),
                    ),
                  if (prepPastClose != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.checkoutPrepPastClose(
                        prepPastClose.prepMinutes,
                        prepPastClose.minutesLeft,
                      ),
                      style: theme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PaymentMethodSection(pickup: viewModel.pickup),
            const SizedBox(height: AppSpacing.md),
            PromoCodeCard(
              controller: promoController,
              applying: viewModel.promoApplying,
              invalid: viewModel.promoInvalid,
              refusal: viewModel.promoRefusal,
              appliedCode: viewModel.appliedPromo?.code,
              appliedDescription: viewModel.appliedPromo == null
                  ? null
                  : l10n.promoDiscountLine(
                      AppNumberFormat.egpFromPiasters(
                        viewModel.appliedPromo!.discountTotalPiasters,
                        lang,
                      ),
                    ),
              canApply: summary.deliveryPiasters != null,
              // no price and no refusal: the card explains a dead Apply while
              // the first read is on the wire, and stays quiet once the summary
              // above is the thing saying why there is no price
              needsPrice: promoNeedsPrice(
                hasPrice: summary.deliveryPiasters != null,
                refused: viewModel.quoteFailed,
              ),
              onApply: () => viewModel.applyPromo(promoController.text),
              onRemove: () {
                viewModel.removePromo();
                promoController.clear();
              },
              onTextChanged: viewModel.promoTextChanged,
            ),
            if (note.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.specialRequestTitle,
                      style: theme.titleSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppBidiText(note, style: theme.bodyMedium),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            OrderSummaryCard(
              itemCount: summary.itemCount,
              itemsTotalPiasters: summary.itemsTotalPiasters,
              deliveryPiasters: summary.deliveryPiasters,
              discountPiasters: summary.discountPiasters,
              totalPiasters: summary.totalPiasters,
              showDelivery: !viewModel.pickup,
              pricing: viewModel.quoteReading,
              pricingFailed: viewModel.quoteFailed,
              failureCode: viewModel.quoteFailureCode,
              // the lines are step 1 and clearing the cart is step 1's job
              onRetry: viewModel.retryQuote,
            ),
            const SizedBox(height: AppSpacing.md),
            const CancelWindowNote(),
          ],
        );
      },
    );
  }
}

/// Whether the promo card has to explain why Apply is not available.
///
/// A cart with no price and no refusal is waiting (or can never price), so the
/// card says a code is checked once there is a price. Once the quote has been
/// refused the summary above says why, and a second explanation would be noise.
bool promoNeedsPrice({required bool hasPrice, required bool refused}) =>
    !hasPrice && !refused;

/// One line of the recap: what it is, and what the customer chose.
class _RecapRow extends StatelessWidget {
  const _RecapRow({required this.label, required this.value, this.detail});

  final String label;
  final String value;

  /// The customer's own word for the place, under the line, when they gave one.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final detail = this.detail;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          AppBidiText(value, style: theme.bodyMedium),
          if (detail != null && detail.isNotEmpty)
            Text(
              detail,
              style: theme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
