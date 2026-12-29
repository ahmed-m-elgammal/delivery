import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../cart_view_model.dart';
import 'checkout_lines.dart';
import 'order_summary_card.dart';
import 'special_request_row.dart';
import 'special_request_sheet.dart';

/// Step 1 of the checkout: what the customer is buying, and anything the shop
/// should know about it.
///
/// The lines used to live behind the summary's info button, in a sheet. They
/// are the first thing a checkout should show, so they are the step itself,
/// grouped by shop, with the same stepper the sheet had. The summary card
/// underneath keeps the order-level numbers, which are the server's quote for
/// the address this order currently goes to.
class CheckoutCartStep extends StatelessWidget {
  const CheckoutCartStep({
    required this.viewModel,
    required this.noteController,
    this.onAddMoreItems,
    super.key,
  });

  final CartViewModel viewModel;

  /// The note the customer is writing, owned by the screen so a placed order
  /// can clear it.
  final TextEditingController noteController;

  /// "Add more items" returns to where the customer came from; null pops the
  /// checkout.
  final VoidCallback? onAddMoreItems;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Builder(
      builder: (context) {
        final summary = viewModel.summary;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.orderSummaryDetails,
                    style: theme.titleMedium?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                  CheckoutLines(
                    parts: viewModel.parts,
                    onQuantity: viewModel.setQuantity,
                  ),
                ],
              ),
            ),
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
              // the lines are this step: there is nowhere for the info button
              // to take the customer that is not already on screen
              onClear: viewModel.clearCart,
              canClear: !viewModel.placing,
              onRetry: viewModel.retryQuote,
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
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: l10n.addMoreItems,
              kind: AppButtonKind.text,
              onPressed:
                  onAddMoreItems ?? () => Navigator.of(context).maybePop(),
            ),
          ],
        );
      },
    );
  }
}
