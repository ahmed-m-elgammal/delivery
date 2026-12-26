import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/vendor.dart';
import 'section_header.dart';
import 'vendor_card.dart';

/// A titled home section of vendor cards (tasks 5.5). Hidden when it
/// has no vendors, so a new area never shows an empty heading.
class VendorSection extends StatelessWidget {
  const VendorSection({
    required this.title,
    required this.vendors,
    required this.onVendorTap,
    this.onCall,
    this.showLiveStatus = true,
    super.key,
  });

  final String title;
  final List<Vendor> vendors;
  final ValueChanged<Vendor> onVendorTap;

  /// Threaded to the cards; only the offline home passes one (idea 11).
  final ValueChanged<String>? onCall;

  /// Cached status can be hours old, so offline cards hide the live badge.
  final bool showLiveStatus;

  @override
  Widget build(BuildContext context) {
    if (vendors.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        // The card surface starts AppSpacing.xs inside this column (Material's
        // own card margin), so the heading carries the same inset to sit on
        // the card's edge instead of 4 px proud of it (Ali 84153689).
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
          child: SectionHeader(title: title),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final vendor in vendors)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: VendorCard(
              vendor: vendor,
              onTap: () => onVendorTap(vendor),
              onCall: onCall,
              showLiveStatus: showLiveStatus,
            ),
          ),
      ],
    );
  }
}
