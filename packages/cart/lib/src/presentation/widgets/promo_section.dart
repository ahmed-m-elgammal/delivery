import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../cart_view_model.dart';
import 'promo_code_card.dart';

/// The promo code card, as the checkout list draws it.
///
/// Its own widget because the screen is at the line cap and this block is one
/// control with its own strings: the code, what the backend says it is worth,
/// and the two ways it can be wrong.
class PromoSection extends StatelessWidget {
  const PromoSection({
    required this.viewModel,
    required this.controller,
    required this.canApply,
    super.key,
  });

  final CartViewModel viewModel;
  final TextEditingController controller;

  /// Whether the cart has a price to apply a code against yet.
  final bool canApply;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final applied = viewModel.appliedPromo;
    return PromoCodeCard(
      controller: controller,
      applying: viewModel.promoApplying,
      invalid: viewModel.promoInvalid,
      refusal: viewModel.promoRefusal,
      appliedCode: applied?.code,
      appliedDescription: applied == null
          ? null
          : l10n.promoDiscountLine(
              AppNumberFormat.egpFromPiasters(
                applied.discountTotalPiasters,
                lang,
              ),
            ),
      canApply: canApply,
      needsPrice: !canApply,
      onApply: () => viewModel.applyPromo(controller.text),
      onRemove: () {
        viewModel.removePromo();
        controller.clear();
      },
      onTextChanged: viewModel.promoTextChanged,
    );
  }
}
