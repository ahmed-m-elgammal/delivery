import 'package:flutter/widgets.dart';

import 'cart_view_model.dart';
import 'widgets/payment_method_section.dart';

/// The payment method block of the checkout, next to the section it draws.
///
/// It exists so the screen does not have to know how the balance reaches the
/// section: the view model owns the balance facts, the section draws them, and
/// this joins the two. One line on the screen, one place to change the wiring.
class CheckoutPaymentSection extends StatelessWidget {
  const CheckoutPaymentSection({
    required this.viewModel,
    this.pickup = false,
    super.key,
  });

  final CartViewModel viewModel;
  final bool pickup;

  @override
  Widget build(BuildContext context) => PaymentMethodSection(
    pickup: pickup,
    balancePiasters: viewModel.balancePiasters,
    useBalance: viewModel.useBalance,
    balanceCovers: viewModel.balanceCoversTotal,
    onUseBalance: viewModel.setUseBalance,
  );
}
