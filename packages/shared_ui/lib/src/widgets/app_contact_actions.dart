import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_button.dart';

/// Call and WhatsApp side by side: the vendor page's contact row and the
/// support row on the order screens (AGENTS.md rule 3, one widget for both).
///
/// Each button is drawn only when its action is given, so a screen never
/// shows a control that does nothing: a vendor with a phone and no WhatsApp
/// gets Call alone, and a screen with neither draws no row at all. The row
/// follows the text direction, so it reads Call-then-WhatsApp in English and
/// WhatsApp-then-Call in Arabic without any `left`/`right`.
class AppContactActions extends StatelessWidget {
  const AppContactActions({
    required this.callLabel,
    required this.whatsAppLabel,
    this.onCall,
    this.onWhatsApp,
    super.key,
  });

  /// Already-localized label for the Call button (rule 2).
  final String callLabel;

  /// Already-localized label for the WhatsApp button (rule 2).
  final String whatsAppLabel;

  /// Opens the dialler; null leaves the Call button out.
  final VoidCallback? onCall;

  /// Opens WhatsApp; null leaves the WhatsApp button out.
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    if (onCall == null && onWhatsApp == null) return const SizedBox.shrink();
    return Row(
      children: [
        if (onCall != null)
          Expanded(
            child: AppButton(
              label: callLabel,
              kind: AppButtonKind.secondary,
              leading: const Icon(Icons.call_rounded, size: AppIconSize.meta),
              onPressed: onCall,
            ),
          ),
        if (onCall != null && onWhatsApp != null)
          const SizedBox(width: AppSpacing.sm),
        if (onWhatsApp != null)
          Expanded(
            child: AppButton(
              label: whatsAppLabel,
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
