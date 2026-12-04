import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/offer.dart';
import 'offer_popup_view_model.dart';

/// Shows the newest live offer over the home screen, once per app open.
/// A tap on "Use code" hands the code to [onApplyCode] (the cart applies it).
Future<void> showOfferPopup(
  BuildContext context,
  OfferPopupViewModel viewModel, {
  ValueChanged<String>? onApplyCode,
}) async {
  final offer = await viewModel.takeNext();
  if (offer == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => OfferPopup(offer: offer, onApplyCode: onApplyCode),
  );
}

/// The popup itself: title, text, the code if there is one, and a close
/// button. Dismissible by the button or a tap outside.
class OfferPopup extends StatelessWidget {
  const OfferPopup({required this.offer, this.onApplyCode, super.key});

  final Offer offer;
  final ValueChanged<String>? onApplyCode;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final theme = Theme.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final code = offer.promoCode;
    return AlertDialog(
      title: Text(offer.title(languageCode)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(offer.body(languageCode)),
          if (code != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(l10n.offerCodeLabel, style: theme.textTheme.labelMedium),
            const SizedBox(height: AppSpacing.xs),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: SelectableText(
                  code,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.onPrimarySoft,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        AppButton(
          label: l10n.offerClose,
          kind: AppButtonKind.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
        if (code != null && onApplyCode != null)
          AppButton(
            label: l10n.offerUseCode,
            onPressed: () {
              onApplyCode!(code);
              Navigator.of(context).pop();
            },
          ),
      ],
    );
  }
}
