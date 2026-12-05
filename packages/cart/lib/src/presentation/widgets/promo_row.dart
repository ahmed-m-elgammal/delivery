import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// Promo code row (tasks 5.9/5.10 promo apply flow), three states:
/// editable field with Apply, applied promo card with remove, and the
/// invalid-code field error. All state and callbacks come from the
/// view; this widget only renders.
class PromoRow extends StatelessWidget {
  const PromoRow({
    required this.controller,
    required this.applying,
    required this.invalid,
    required this.appliedCode,
    required this.appliedDescription,
    required this.onApply,
    required this.onRemove,
    required this.onTextChanged,
    super.key,
  });

  /// The promo field's text, owned by the view.
  final TextEditingController controller;

  /// True while the code validates; Apply shows a loading state.
  final bool applying;

  /// True when the last code failed validation; the field shows the
  /// error until the text changes or a code applies.
  final bool invalid;

  /// Applied promo code and what the backend says it is worth, or null
  /// when no promo applies. The line is built from the backend's amount,
  /// never from a client-side calculation.
  final String? appliedCode;
  final String? appliedDescription;

  final VoidCallback onApply;
  final VoidCallback onRemove;
  final VoidCallback onTextChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final applied = appliedCode != null;
    if (applied) {
      return AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appliedCode!,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (appliedDescription != null)
                    Text(
                      appliedDescription!,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.removePromo,
              onPressed: onRemove,
            ),
          ],
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AppTextField(
            label: l10n.promoCodeHint,
            controller: controller,
            enabled: !applying,
            error: invalid ? l10n.invalidPromo : null,
            onChanged: (_) => onTextChanged(),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Padding(
          // aligns the button with the field box, above helper/error
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: AppButton(
            label: l10n.applyPromo,
            kind: AppButtonKind.secondary,
            loading: applying,
            onPressed: applying ? null : onApply,
          ),
        ),
      ],
    );
  }
}
