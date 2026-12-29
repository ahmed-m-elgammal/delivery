import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../promo_refusal_text.dart';

/// The promo code row (Ali's reference, 17 Dec): its own card, a title and a
/// one-line hint, and Apply on the trailing side. Tapping Apply opens the field
/// in place, so the code never takes a row of the page until the customer has
/// one to type.
///
/// The discount is the backend's number (0029 `price_cart_promo`), never a
/// percentage worked out here.
class PromoCodeCard extends StatefulWidget {
  const PromoCodeCard({
    required this.controller,
    required this.applying,
    required this.invalid,
    this.refusal,
    required this.appliedCode,
    required this.appliedDescription,
    required this.canApply,
    this.needsPrice = false,
    required this.onApply,
    required this.onRemove,
    required this.onTextChanged,
    super.key,
  });

  /// The code as typed; owned by the view.
  final TextEditingController controller;

  /// A code is being priced; Apply shows its loading state.
  final bool applying;

  /// The last code failed; the field shows the error.
  final bool invalid;

  /// Why it failed, in the backend's own word, so the field says the reason
  /// instead of one sentence for all of them. Null when the refusal named none.
  final String? refusal;

  /// The applied code and what the backend says it is worth, or null.
  final String? appliedCode;
  final String? appliedDescription;

  /// False while the order has no price yet: a code is priced against the fee,
  /// so there is nothing to price it against.
  final bool canApply;

  /// True only when there is no price and none is coming, so the card explains
  /// the dead button. A quote that is still loading, or one that was refused,
  /// is already explained by the summary above: this stays false so the same
  /// state never carries two explanations.
  final bool needsPrice;

  final VoidCallback onApply;
  final VoidCallback onRemove;
  final VoidCallback onTextChanged;

  @override
  State<PromoCodeCard> createState() => _PromoCodeCardState();
}

class _PromoCodeCardState extends State<PromoCodeCard> {
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    // a code picked on the home page arrives already refused
    if (widget.invalid) _announceRejection();
  }

  @override
  void didUpdateWidget(PromoCodeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.invalid && !oldWidget.invalid) _announceRejection();
  }

  /// Says the refusal out loud, once, when it arrives.
  ///
  /// The message is the field's own `errorText`, which lives inside the
  /// decoration: it has no node of its own to mark as a live region, and the
  /// field's node cannot be one either - it would re-announce the value on
  /// every keystroke. The customer has just pressed Apply, so nothing moves
  /// focus back to the field and nothing else would read the reason.
  void _announceRejection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l10n = CartLocalizations.of(context);
      SemanticsService.sendAnnouncement(
        View.of(context),
        promoRefusalText(l10n, reason: widget.refusal),
        Directionality.of(context),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final applied = widget.appliedCode;
    if (applied != null) {
      return AppCard(
        child: Row(
          children: [
            const _PromoBadge(),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(applied, style: theme.titleMedium),
                  if (widget.appliedDescription != null)
                    Text(
                      widget.appliedDescription!,
                      style: theme.bodySmall?.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.removePromo,
              onPressed: widget.onRemove,
            ),
          ],
        ),
      );
    }
    // a code that failed keeps the field open with the error under it: a
    // collapsed card would hide the reason the code picked on the home page
    // did not apply
    if (!_editing && !widget.invalid) {
      return AppCard(
        child: Row(
          children: [
            const _PromoBadge(),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.promoCodeTitle, style: theme.titleMedium),
                  Text(
                    l10n.promoCodeSubtitle,
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  // a code is priced against the delivery fee, so there is
                  // nothing to check it against yet: said, rather than left as
                  // a button that does nothing
                  if (widget.needsPrice)
                    Text(
                      l10n.promoNeedsPrice,
                      style: theme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            AppButton(
              label: l10n.applyPromo,
              kind: AppButtonKind.secondary,
              onPressed: widget.canApply
                  ? () => setState(() => _editing = true)
                  : null,
            ),
          ],
        ),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: l10n.promoCodeHint,
            controller: widget.controller,
            enabled: !widget.applying,
            error: widget.invalid
                ? promoRefusalText(l10n, reason: widget.refusal)
                : null,
            onChanged: (_) => widget.onTextChanged(),
          ),
          if (widget.needsPrice)
            Text(
              l10n.promoNeedsPrice,
              style: theme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: l10n.applyPromo,
                  kind: AppButtonKind.secondary,
                  loading: widget.applying,
                  onPressed: widget.applying ? null : widget.onApply,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton(
                label: l10n.promoCodeCancel,
                kind: AppButtonKind.text,
                onPressed: () => setState(() => _editing = false),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PromoBadge extends StatelessWidget {
  const _PromoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSize.iconBadge,
      height: AppSize.iconBadge,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const Icon(
        Icons.percent_rounded,
        size: AppIconSize.rowLeading,
        color: AppColors.primary,
      ),
    );
  }
}
