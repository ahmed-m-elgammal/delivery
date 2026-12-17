import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/contact_links.dart';

/// Call and WhatsApp actions under the vendor info card (wireframe 2-vendor).
///
/// One row per number the app can dial, and each row acts on the number it
/// names: a page that lists two numbers and dials one of them silently is a
/// page that calls the wrong shop. When the branch lists a single number the
/// buttons keep their plain labels, because the number directly above them is
/// the only one there is; with more than one number on the page every button
/// carries the number it dials.
///
/// The row is the compact form (icon and label as text, not a full-width
/// outlined button): the menu is what the page is for, and a button that wide
/// under the info card read as the bigger thing on the screen.
///
/// Each button is drawn only when the composition root gave an action for it:
/// the catalog package holds no platform call, so the app opens the `tel:` and
/// `wa.me` links (see `contact_links.dart` for the number normalization). A
/// branch with no number at all draws nothing here, and the screen says so in
/// one line instead. WhatsApp is offered for a mobile only: a landline has no
/// WhatsApp, so that row carries Call alone.
class VendorContactButtons extends StatelessWidget {
  const VendorContactButtons({
    required this.numbers,
    this.labelWithNumber = false,
    this.onCall,
    this.onWhatsApp,
    super.key,
  });

  /// The numbers a button may act on, in the order the page lists them.
  final List<String> numbers;

  /// True when the page lists more than one number, so every button names the
  /// number it dials.
  final bool labelWithNumber;

  /// Opens a number in the dialer; null leaves the Call button out.
  final ValueChanged<String>? onCall;

  /// Opens a number in WhatsApp; null leaves the WhatsApp button out.
  final ValueChanged<String>? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    if (numbers.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (var i = 0; i < numbers.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          AppContactActions(
            compact: true,
            callLabel: labelWithNumber
                ? l10n.callNumber(numbers[i])
                : l10n.call,
            whatsAppLabel: labelWithNumber
                ? l10n.whatsappNumber(numbers[i])
                : l10n.whatsapp,
            onCall: onCall == null ? null : () => onCall!(numbers[i]),
            // WhatsApp reaches a mobile only: a landline would open a chat
            // nobody is on, so that number gets the Call button alone
            onWhatsApp: onWhatsApp == null || !isEgyptMobile(numbers[i])
                ? null
                : () => onWhatsApp!(numbers[i]),
          ),
        ],
      ],
    );
  }
}
