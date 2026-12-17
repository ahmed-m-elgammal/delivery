import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The help row under the order: Call and WhatsApp to the shop that is cooking
/// this order, from `vendor_branches.phones` (the only number that reaches
/// someone who can actually fix it).
///
/// Each action is drawn only when it exists: no phone on the branch, or a
/// number WhatsApp cannot reach, and the button is simply not there. A cart
/// from more than one shop has no single number, so the screen hands this
/// widget nothing and it draws nothing.
class CheckoutHelpRow extends StatelessWidget {
  const CheckoutHelpRow({
    required this.onCall,
    required this.onWhatsApp,
    super.key,
  });

  final VoidCallback? onCall;
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    if (onCall == null && onWhatsApp == null) return const SizedBox.shrink();
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          l10n.supportTitle,
          textAlign: TextAlign.center,
          style: theme.bodySmall?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppContactActions(
          callLabel: l10n.vendorCall,
          whatsAppLabel: l10n.vendorWhatsApp,
          onCall: onCall,
          onWhatsApp: onWhatsApp,
        ),
      ],
    );
  }
}
