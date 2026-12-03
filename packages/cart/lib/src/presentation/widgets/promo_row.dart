import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Promo code field with one-tap Apply (tasks 5.10). Both render
/// disabled until the promo module lands (MVVM audit A14 convention).
class PromoRow extends StatelessWidget {
  const PromoRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: AppTextField(label: l10n.promoCodeHint, enabled: false),
        ),
        const SizedBox(width: AppSpacing.sm),
        AppButton(
          label: l10n.applyPromo,
          kind: AppButtonKind.secondary,
          onPressed: null, // promo module lands separately
        ),
      ],
    );
  }
}
