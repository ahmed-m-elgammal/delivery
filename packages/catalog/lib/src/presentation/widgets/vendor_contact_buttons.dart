import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Call and WhatsApp actions under the vendor info card (wireframe
/// 2-vendor). They open a link through the shell's launcher, and stay
/// disabled without a phone number or a launcher.
class VendorContactButtons extends StatelessWidget {
  const VendorContactButtons({
    required this.phone,
    required this.onOpenLink,
    super.key,
  });

  final String phone;
  final void Function(Uri link)? onOpenLink;

  /// Digits only, the form wa.me takes: no plus, spaces or dashes. An
  /// Egyptian local number (leading 0) gets the 20 country code.
  String get _digits {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.startsWith('0') ? '20${digits.substring(1)}' : digits;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final open = onOpenLink;
    final usable = open != null && _digits.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: l10n.call,
            kind: AppButtonKind.secondary,
            leading: const Icon(Icons.call_outlined, size: AppIconSize.meta),
            onPressed: usable
                ? () => open(Uri(scheme: 'tel', path: phone))
                : null,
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
            onPressed: usable
                ? () => open(Uri.https('wa.me', '/$_digits'))
                : null,
          ),
        ),
      ],
    );
  }
}
