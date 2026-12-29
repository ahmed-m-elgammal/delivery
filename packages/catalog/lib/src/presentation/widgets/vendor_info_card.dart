import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/prep_past_close.dart';
import '../../domain/vendor_page_data.dart';
import '../../domain/vendor_page_read_failure.dart';
import '../vendor_kind_glyph.dart';
import 'vendor_hours_block.dart';
import 'vendor_logo_block.dart';
import 'vendor_pill.dart';
import 'vendor_status_pill.dart';

/// Vendor info card overlapping the cover (Ali 52413705's reference):
/// logo block with the Open/Closed badge beside name, categories and
/// the who-delivers pill, then delivery-fee and delivery-time tiles
/// (the rating tile is skipped, ratings are not built), then the
/// address line from wireframe 2-vendor. No phone line and no Call or
/// WhatsApp button: the customer app shows the address only (Ali, 27 Dec).
class VendorInfoCard extends StatelessWidget {
  const VendorInfoCard({required this.data, this.now, super.key});

  final VendorPageData data;

  /// The clock the prep-versus-closing line counts from; tests pin it. A page
  /// that has nothing to say never reads it.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final vendor = data.vendor;
    final fleetLabel = vendorFleetLabel(l10n, vendor.fleet);
    // the delivery-time tile says how long the kitchen needs; when that runs
    // past the closing time, the same quiet line says so here rather than
    // letting the customer find out from a kitchen that had to choose
    final prepPastClose = PrepPastClose.of(vendor, now ?? DateTime.now());
    // the address a customer may read, or the one honest line when the branch
    // has none: a page that prints nothing where the address belongs reads as
    // a page that forgot it
    final address = data.address(languageCode);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vendor.name(languageCode),
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: AppFontWeights.emphasis,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      vendor.categories(languageCode),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    VendorPill(label: fleetLabel),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              VendorLogoBlock(
                status: vendor.status,
                // the same glyph the home card drew: a pharmacy's page is not
                // a storefront (0341)
                icon: vendorKindGlyph(vendor.typeCode),
                logoKey: vendor.logoKey,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  value: l10n.vendorFeeValue(
                    AppNumberFormat.egpFromPiasters(
                      vendor.deliveryFeePiasters,
                      languageCode,
                    ),
                    l10n.currencyEgp,
                  ),
                  caption: l10n.vendorFeeCaption,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatTile(
                  value: l10n.vendorCardEta(
                    AppNumberFormat.digitsOf(vendor.etaText, languageCode),
                  ),
                  caption: l10n.vendorTimeCaption,
                ),
              ),
            ],
          ),
          if (prepPastClose != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.vendorPrepPastClose(
                prepPastClose.prepMinutes,
                prepPastClose.minutesLeft,
              ),
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          AppBidiText(
            // a branch read that failed is not a vendor without an address:
            // the page says the address could not be loaded, which is what it
            // knows, instead of printing "no address" as a fact
            data.branchUnavailable
                ? l10n.vendorAddressUnavailable
                : address.isEmpty
                ? l10n.vendorNoAddress
                : address,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          // a test build names the read behind that line, so a screenshot from
          // a phone says why the address is missing (SHOW_LOAD_DETAILS)
          if (showLoadDetails && data.branchError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            AppBidiText(
              readFailureDetail('branch', data.branchError!),
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          // the week, and a holiday named when one is running (0163)
          VendorHoursBlock(
            hours: data.hours,
            closure: data.closure,
            // null when the branch is named after the vendor: the page says
            // the vendor's name once, in the title
            branchName: data.branchLabel(languageCode),
          ),
        ],
      ),
    );
  }
}

/// One stat on the info card (delivery fee, delivery time): bold value
/// over a small caption on a neutral tile.
class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.caption});

  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.neutralTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            caption,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
