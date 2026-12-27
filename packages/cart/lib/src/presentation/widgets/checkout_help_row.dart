import 'package:catalog/catalog.dart';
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

/// The shop's own numbers for the help row: Call whenever the branch has a
/// phone, WhatsApp only when that number is an Egyptian mobile (so the button
/// never opens a dead chat). A cart from more than one shop has no single shop
/// to call, and a build with no launcher can open nothing, so both are null.
({VoidCallback? call, VoidCallback? whatsApp}) vendorHelpActions({
  required List<CartVendorPart> parts,
  required void Function(Uri link)? open,
  required String message,
}) {
  if (open == null || parts.length != 1) return (call: null, whatsApp: null);
  // her numbers are hers (0343): a home kitchen's cart offers no Call and no
  // WhatsApp, because both would dial the phone in her kitchen
  if (parts.first.vendor.isHomeKitchen) return (call: null, whatsApp: null);
  final phones = parts.first.vendor.branchPhones;
  if (phones.isEmpty) return (call: null, whatsApp: null);
  final phone = phones.first;
  final call = telUri(phone);
  final whatsApp = whatsAppUri(phone, text: message);
  return (
    call: call == null ? null : () => open(Uri.parse(call)),
    whatsApp: whatsApp == null ? null : () => open(Uri.parse(whatsApp)),
  );
}
