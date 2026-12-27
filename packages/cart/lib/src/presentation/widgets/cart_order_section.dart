import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../cart_view_model.dart';
import 'order_summary_card.dart';
import 'order_summary_sheet.dart';
import 'promo_code_card.dart';
import 'special_request_row.dart';
import 'special_request_sheet.dart';

/// What the customer is buying and what it costs: the summary the server priced,
/// the code applied to it, and the note for the shop.
///
/// Three rows that only make sense together - a code is priced against the fee
/// the summary shows, and the note travels with the same order - so they are one
/// section rather than three things the screen assembles in its build method.
class CartOrderSection extends StatelessWidget {
  const CartOrderSection({
    required this.viewModel,
    required this.promoController,
    required this.noteController,
    required this.lang,
    this.onAddMoreItems,
    super.key,
  });

  final CartViewModel viewModel;

  /// The code the customer is typing; the screen owns it so a placed order can
  /// clear it.
  final TextEditingController promoController;

  /// The note the customer is writing, owned by the screen for the same reason.
  final TextEditingController noteController;

  /// The language the discount line is formatted in.
  final String lang;

  /// What "add more items" does when the sheet is dismissed; the screen's
  /// default is to close the cart.
  final VoidCallback? onAddMoreItems;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final summary = viewModel.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderSummaryCard(
          itemCount: summary.itemCount,
          itemsTotalPiasters: summary.itemsTotalPiasters,
          deliveryPiasters: summary.deliveryPiasters,
          discountPiasters: summary.discountPiasters,
          totalPiasters: summary.totalPiasters,
          showDelivery: !viewModel.pickup,
          pricing: viewModel.quoteReading,
          pricingFailed: viewModel.quoteFailed,
          onClear: viewModel.clearCart,
          canClear: !viewModel.placing,
          onShowLines: () => openOrderSummary(
            context,
            viewModel: viewModel,
            onAddMore:
                onAddMoreItems ?? () => Navigator.of(context).maybePop(),
          ),
          onRetry: viewModel.retryQuote,
        ),
        const SizedBox(height: AppSpacing.md),
        PromoCodeCard(
          controller: promoController,
          applying: viewModel.promoApplying,
          invalid: viewModel.promoInvalid,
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
          onApply: () => viewModel.applyPromo(promoController.text),
          onRemove: () {
            viewModel.removePromo();
            promoController.clear();
          },
          onTextChanged: viewModel.promoTextChanged,
        ),
        const SizedBox(height: AppSpacing.md),
        SpecialRequestRow(
          note: viewModel.note,
          onOpen: () async {
            final note = await openSpecialRequest(
              context,
              note: viewModel.note,
            );
            if (note != null) noteController.text = note;
          },
        ),
      ],
    );
  }
}
