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
    required this.seeAll,
    required this.vendors,
    required this.onVendorTap,
    super.key,
  });

  final String title;
  final String seeAll;
  final List<Vendor> vendors;
  final ValueChanged<Vendor> onVendorTap;

  @override
  Widget build(BuildContext context) {
    if (vendors.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        SectionHeader(title: title, action: seeAll),
        const SizedBox(height: AppSpacing.sm),
        for (final vendor in vendors)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: VendorCard(vendor: vendor, onTap: () => onVendorTap(vendor)),
          ),
      ],
    );
  }
}
