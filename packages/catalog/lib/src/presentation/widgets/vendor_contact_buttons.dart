import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Call and WhatsApp actions under the vendor info card (wireframe 2-vendor).
///
/// The buttons only light up when the composition root gave an action for
/// them: the catalog package holds no platform call, so the app opens the
/// `tel:` and `wa.me` links (see `contact_links.dart` for the number
/// normalization). With no phone on the branch the row is not drawn at all
/// rather than shown disabled.
class VendorContactButtons extends StatelessWidget {
  const VendorContactButtons({this.onCall, this.onWhatsApp, super.key});

  /// Opens the branch's number in the dialer; null disables the button.
  final VoidCallback? onCall;

  /// Opens the branch's number in WhatsApp; null disables the button.
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    if (onCall == null && onWhatsApp == null) return const SizedBox.shrink();
    final l10n = CatalogLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: l10n.call,
            kind: AppButtonKind.secondary,
            leading: const Icon(Icons.call_rounded, size: AppIconSize.meta),
            onPressed: onCall,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: AppButton(
            label: l10n.whatsapp,
            kind: AppButtonKind.secondary,
            leading: const Icon(
              Icons.chat_bubble_rounded,
              size: AppIconSize.meta,
            ),
            onPressed: onWhatsApp,
          ),
        ),
      ],
    );
  }
}
