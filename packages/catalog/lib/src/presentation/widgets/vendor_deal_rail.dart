import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/vendor.dart';
import '../../domain/vendor_branding.dart';
import '../vendor_glyph.dart';
import 'section_header.dart';

/// Home's deals rail: one card per shop that carries a live offer.
///
/// Ali, 26 Dec 2026: it appears only when a shop really has an offer, and it
/// hides completely when none does - no heading, no empty box, no gap. What it
/// draws is the claim an admin approved and that is inside its window (0341),
/// handed to it by the card read; this widget decides nothing, so it cannot
/// invent a claim and cannot show a shop that has none.
///
/// A rail rather than a section of rows: it sits at the top of the page, it is
/// meant to be read across, and five shops in a rail cost the height of one
/// card instead of five. It mirrors with the rest of the page: the list runs
/// from the leading edge and every card is laid out with directional insets, so
/// Arabic reads right to left with no separate build.
class VendorDealRail extends StatelessWidget {
  const VendorDealRail({required this.vendors, this.onVendorTap, super.key});

  /// The shops to draw, in the order the page lists them. Empty hides the rail.
  final List<Vendor> vendors;

  /// Tap on a card; the home body pushes the vendor page.
  final ValueChanged<Vendor>? onVendorTap;

  @override
  Widget build(BuildContext context) {
    if (vendors.isEmpty) return const SizedBox.shrink();
    final l10n = CatalogLocalizations.of(context);
    final tap = onVendorTap;
    // a card's height is fixed so the rail is one band, but larger system text
    // needs a taller band: past 1.3 the words stop being legible anyway, so the
    // rail caps there and grows with it instead of clipping the offer
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return Padding(
      // the rail owns its own gap, so the page can drop it in without knowing
      // whether it will draw anything
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            // the card surface starts AppSpacing.xs inside this column, the
            // same inset every section heading carries
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
            child: SectionHeader(title: l10n.dealsTitle),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: AppSize.dealCard * scale,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              // the page already pads the rail on both sides; the list keeps
              // that padding so the first card lines up with the heading
              padding: EdgeInsets.zero,
              itemCount: vendors.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(width: AppSpacing.sm),
              itemBuilder: (context, index) {
                final vendor = vendors[index];
                return VendorDealCard(
                  vendor: vendor,
                  onTap: tap == null ? null : () => tap(vendor),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One shop in the deals rail: its own picture, the offer it was approved to
/// say, and the real time and fee every card on home shows.
class VendorDealCard extends StatelessWidget {
  const VendorDealCard({required this.vendor, this.onTap, super.key});

  final Vendor vendor;

  /// Card tap; null leaves the card a plain surface.
  final VoidCallback? onTap;

  /// The shop's own food, at the size a rail tile has room for. The cover
  /// rather than the logo: a rail of glyphs would be the list of names this
  /// page is being fixed for, and the cover is the picture the card above
  /// already shows.
  Widget _picture() {
    final address = brandingPhotoUrl(vendor.coverKey);
    final placeholder = AppPhotoPlaceholder(
      radius: AppRadius.sm,
      iconSize: AppIconSize.dealLogo,
      icon: vendorGlyph(vendor.typeCode),
      muted: vendor.isClosed,
    );
    return Opacity(
      opacity: vendor.isClosed ? AppOpacity.dimmed : 1,
      child: SizedBox(
        width: AppSize.dealLogo,
        height: AppSize.dealLogo,
        child: address == null
            ? placeholder
            : AppImage.network(
                address,
                fit: BoxFit.cover,
                radius: AppRadius.sm,
                fallback: placeholder,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final closed = vendor.isClosed;
    final offer = vendor.offer(languageCode);
    final metaStyle = textTheme.bodySmall?.copyWith(
      color: AppColors.textSecondary,
    );
    return SizedBox(
      width: AppSize.dealCardWidth,
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _picture(),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    vendor.name(languageCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                      color: closed ? AppColors.textSecondary : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (offer != null)
              Text(
                offer,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: AppFontWeights.emphasis,
                  color: AppColors.primary,
                ),
              ),
            const Spacer(),
            Text(
              l10n.vendorCardMeta(
                AppNumberFormat.digitsOf(vendor.etaText, languageCode),
                AppNumberFormat.egpFromPiasters(
                  vendor.deliveryFeePiasters,
                  languageCode,
                ),
                l10n.currencyEgp,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: metaStyle,
            ),
            if (closed)
              Text(
                vendor.opensAt == null
                    ? vendor.hoursLine(languageCode)
                    : l10n.vendorCardOpensAt(
                        AppDateFormat.time(vendor.opensAt!, languageCode),
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: metaStyle,
              ),
          ],
        ),
      ),
    );
  }
}
