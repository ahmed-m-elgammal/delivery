import 'package:core/core.dart';
import 'package:help/help.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// What the cart hands its footer: the dashboard's support number and the
/// app's one external-link launcher (null on a build with none).
typedef CartSupport = ({
  SupportContacts contacts,
  void Function(Uri link)? open,
});

/// Nothing configured: the footer draws no help row at all.
const CartSupport noCartSupport = (
  contacts: SupportContacts.none(),
  open: null,
);

/// The cart's footer help row (tasks 5.13, rules-v1 6.2): Call and WhatsApp
/// to the number the dashboard sets, so help is one tap away before the order
/// exists.
///
/// A build with no number configured, or with nothing that opens a link,
/// draws nothing at all: a customer with a problem should never tap a line
/// that does nothing.
class SupportFooter extends StatelessWidget {
  const SupportFooter({
    required this.support,
    required this.message,
    this.open,
    super.key,
  });

  /// The dashboard's support number, from the composition root.
  final SupportContacts support;

  /// The WhatsApp text prefilled from here, before the order has a number.
  final String message;

  /// The app's one external-link launcher; null on a build with none.
  final void Function(Uri link)? open;

  @override
  Widget build(BuildContext context) {
    final actions = supportActions(
      contacts: support,
      message: message,
      open: open,
    );
    if (actions.call == null && actions.whatsApp == null) {
      return const SizedBox.shrink();
    }
    final l10n = CartLocalizations.of(context);
    return Column(
      children: [
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.supportTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
        const SizedBox(height: AppSpacing.xs),
        AppContactActions(
          callLabel: l10n.supportCall,
          whatsAppLabel: l10n.supportWhatsApp,
          onCall: actions.call,
          onWhatsApp: actions.whatsApp,
        ),
      ],
    );
  }
}
