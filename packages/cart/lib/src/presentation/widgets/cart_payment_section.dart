import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'cancel_window_note.dart';
import 'payment_method_section.dart';

/// How the customer pays and what they are promised about cancelling: the two
/// lines under the order, in the order the reference draws them. The shop's own
/// number left this section with Ali's 27 Dec decision - the customer app shows
/// the address only.
///
/// The cancel promise is drawn only when the build could read the checkout
/// policy at all: a build with no backend behind it promises no cancel feature
/// rather than a line that does nothing (CancelWindowNote, 0363).
class CartPaymentSection extends StatelessWidget {
  const CartPaymentSection({
    required this.pickup,
    super.key,
  });

  /// Collected from the branch rather than delivered: cash at the branch.
  final bool pickup;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        PaymentMethodSection(pickup: pickup),
        // unconditional: the promise is the shop's answer now, not a number of
        // minutes (0363), so a build that could not read the setting still
        // prints it
        const SizedBox(height: AppSpacing.md),
        const CancelWindowNote(),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}
