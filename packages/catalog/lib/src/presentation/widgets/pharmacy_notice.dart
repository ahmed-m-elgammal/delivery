import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// The line a pharmacy's page carries above its menu: what the shop sells
/// through the app, and what it never sells.
///
/// The rule it states is Ali's (26 Dec 2026: a pharmacy sells shelf goods only,
/// never a medicine). The notice is a builder pick of the same day - where it
/// sits, that it is the app's own words rather than a field an admin types -
/// flagged for him, and he has not seen it.
///
/// It is the customer-facing half of the listing rule. Every item a pharmacy
/// lists is approved by an admin before a customer sees it (AGENTS.md rule 6),
/// so the page can say this and mean it. The words are the app's own, in both
/// languages, because a notice someone has to remember to type into a field is
/// a pharmacy page that can be missing it, and the claim is the same on every
/// pharmacy: health products only, no medicine.
///
/// Drawn in the neutral tint rather than an error or warning colour: nothing
/// has gone wrong on the page, it is telling the customer what the shop is.
class PharmacyNotice extends StatelessWidget {
  const PharmacyNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.neutralTint,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: AppIconSize.headerAction,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // a heading and a sentence rather than one long line: at the
                  // 328 dp a phone gives it, the single sentence wrapped with
                  // "here." stranded on a line of its own
                  AppBidiText(
                    l10n.pharmacyNoticeTitle,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppBidiText(
                    l10n.pharmacyNoticeBody,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
