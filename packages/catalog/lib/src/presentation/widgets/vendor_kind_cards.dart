import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor_kind.dart';

/// Home's browse row: one card per vendor kind, two to a line, the badge on
/// the leading edge (Ali, 25 Dec 2026).
///
/// The row draws the kinds it is handed and nothing else; which kinds exist
/// is the backend's answer, so a kind appears the day its first shop opens
/// and leaves when the last one closes.
class VendorKindCards extends StatelessWidget {
  const VendorKindCards({
    required this.kinds,
    this.selected,
    this.onTap,
    super.key,
  });

  final List<VendorKind> kinds;
  final VendorKind? selected;
  final ValueChanged<VendorKind>? onTap;

  /// Two cards need this much width before the badge and a whole word fit
  /// side by side. Below it a kind takes the line on its own, because a
  /// two-up card that narrow would have to break "Restaurants" mid-word.
  ///
  /// This is the row's own width, not the screen's: home pads the row by
  /// [AppSpacing.md] on each side, so a 360 dp phone offers the row 328. A
  /// two-up card then holds 160, the badge and its gap take 55 of that, and
  /// the words get 89 - enough for "Restaurants", which paints at about 80.
  /// At 320 the same card would leave 69, so that phone gets one kind a line.
  static const double twoUpFrom = 314;

  /// The system text scale stops buying legibility past this and starts
  /// clipping words, so the row caps it and keeps its own sizes.
  static const double maxTextScale = 1.3;

  static String _label(
    CatalogLocalizations l10n,
    VendorKind kind,
    String language,
  ) => switch (kind.code) {
    'restaurant' => l10n.kindRestaurants,
    'market' => l10n.kindMarket,
    'pharmacy' => l10n.kindPharmacy,
    'home_food_made' => l10n.kindHomeFoodMade,
    // a kind this build has no label for yet: the name its own row carries,
    // which is why a new kind needs no code change to be readable
    _ => kind.name(language),
  };

  static String? _subtitle(CatalogLocalizations l10n, VendorKind kind) =>
      switch (kind.code) {
        'restaurant' => l10n.kindRestaurantsSubtitle,
        'market' => l10n.kindMarketSubtitle,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    if (kinds.isEmpty) return const SizedBox.shrink();
    final l10n = CatalogLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final tap = onTap;
    final selectedCode = selected?.code;
    Widget card(VendorKind kind) => VendorKindCard(
      kind: kind,
      label: _label(l10n, kind, language),
      subtitle: _subtitle(l10n, kind),
      selected: kind.code == selectedCode,
      onTap: tap == null ? null : () => tap(kind),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        // larger system text needs proportionally more width for the same
        // words, so a phone that fits two cards at the normal scale gets one
        // card a line once the text grows instead of breaking "Restaurants"
        final scale = MediaQuery.textScalerOf(
          context,
        ).scale(1).clamp(1.0, maxTextScale);
        final twoUp = bounds.maxWidth >= twoUpFrom * scale;
        final lines = <List<VendorKind>>[];
        for (var i = 0; i < kinds.length; i += twoUp ? 2 : 1) {
          final end = i + (twoUp ? 2 : 1);
          lines.add(kinds.sublist(i, end > kinds.length ? kinds.length : end));
        }
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: maxTextScale,
          child: Column(
            children: [
              for (final (index, line) in lines.indexed) ...[
                if (index > 0) const SizedBox(height: AppSpacing.sm),
                IntrinsicHeight(
                  child: Row(
                    // the cards on one line end level with each other
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, kind) in line.indexed) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.sm),
                        Expanded(child: card(kind)),
                      ],
                      // one kind on its own keeps the two-up width instead of
                      // stretching across the screen
                      if (twoUp && kinds.length == 1) ...[
                        const SizedBox(width: AppSpacing.sm),
                        const Expanded(child: SizedBox.shrink()),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One kind: a white card, the badge on the leading edge, the name and what
/// it holds beside it. The card stays white in every state so the badge's
/// transparent surround blends; the choice is shown by the card's edge.
class VendorKindCard extends StatelessWidget {
  const VendorKindCard({
    required this.kind,
    required this.label,
    required this.selected,
    this.subtitle,
    this.onTap,
    super.key,
  });

  final VendorKind kind;
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final detail = subtitle;
    return AppCard(
      onTap: onTap,
      border: selected ? AppColors.primary : AppColors.border,
      // the badge carries its own transparent margin, so the card's own
      // padding on that side stays tight: it is the difference between
      // "All restaurants" fitting on one line at 360 and wrapping
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.sm,
      ),
      // the card carries the button role inside itself; the selected state
      // has to land on that same node, so it goes inside too
      child: Semantics(
        selected: selected,
        child: Row(
          children: [
            VendorKindBadge(kind: kind),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    // two lines, never an ellipsis: a name that needs the
                    // second line gets it
                    maxLines: 2,
                    style: text.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      // the subtitle wraps rather than being cut short
                      style: text.bodySmall?.copyWith(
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

/// The kind's picture: a photo badge whose disc is 86% of the art's width,
/// with the object spilling a little past it.
///
/// The box is sized so the disc paints at [AppSize.vendorKindDisc]; the art is
/// drawn whole, never cropped, recoloured or re-styled. A badge that fails to
/// load still draws its disc, so the card looks deliberate rather than broken.
class VendorKindBadge extends StatelessWidget {
  const VendorKindBadge({required this.kind, super.key});

  final VendorKind kind;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: AppSize.vendorKindBadge,
        height: AppSize.vendorKindBadge,
        child: Image.asset(
          'assets/kinds/${kind.code}.png',
          package: 'shared_ui',
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => Center(
            child: Container(
              width: AppSize.vendorKindDisc,
              height: AppSize.vendorKindDisc,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.kindDisc(kind.code),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
