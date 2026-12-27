import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'cancel_window_note.dart';
import 'checkout_help_row.dart';
import 'payment_method_section.dart';

/// How the customer pays, what they are promised about cancelling, and who to
/// reach when something is wrong: the three lines under the order, in the order
/// the reference draws them.
///
/// The cancel promise is drawn only when the build could read the window it
/// would promise - the scheduled window under a chosen time, the plain one
/// otherwise (CancelWindowNote). A build that could not read it says nothing
/// rather than a number the server would not keep.
class CartPaymentSection extends StatelessWidget {
  const CartPaymentSection({
    required this.pickup,
    required this.cancelWindowMinutes,
    required this.scheduled,
    this.onCall,
    this.onWhatsApp,
    super.key,
  });

  /// Collected from the branch rather than delivered: cash at the branch.
  final bool pickup;

  /// The free-cancel window in minutes, as the backend setting holds it; null
  /// when this build could not read it, and then no promise is printed.
  final int? cancelWindowMinutes;

  /// True for an order placed for a later time, whose window counts back from
  /// the chosen time rather than forward from the tap.
  final bool scheduled;

  /// The shop's number, when it has one.
  final VoidCallback? onCall;

  /// The shop's WhatsApp, when it has one.
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final minutes = cancelWindowMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        PaymentMethodSection(pickup: pickup),
        if (minutes != null) ...[
          const SizedBox(height: AppSpacing.md),
          CancelWindowNote(windowMinutes: minutes, scheduled: scheduled),
        ],
        const SizedBox(height: AppSpacing.md),
        CheckoutHelpRow(onCall: onCall, onWhatsApp: onWhatsApp),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}
