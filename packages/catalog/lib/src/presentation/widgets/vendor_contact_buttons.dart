import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Call and WhatsApp actions under the vendor info card (wireframe
/// 2-vendor). Placeholder taps until call integration lands.
class VendorContactButtons extends StatelessWidget {
  const VendorContactButtons({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: l10n.call,
            kind: AppButtonKind.secondary,
            leading: const Icon(Icons.call_outlined, size: AppIconSize.meta),
            onPressed: null, // disabled until call integration lands (A14)
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: AppButton(
            label: l10n.whatsapp,
            kind: AppButtonKind.secondary,
            leading: const Icon(
              Icons.chat_bubble_outline,
              size: AppIconSize.meta,
            ),
            onPressed: null, // disabled until WhatsApp integration lands (A14)
          ),
        ),
      ],
    );
  }
}
