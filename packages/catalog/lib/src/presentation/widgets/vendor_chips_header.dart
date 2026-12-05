import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/product.dart';
import 'menu_section_chips.dart';

/// The section chips as a pinned sliver header: they stay reachable while
/// the menu scrolls, over the page background so the rows never show
/// through them.
class VendorChipsHeader extends SliverPersistentHeaderDelegate {
  const VendorChipsHeader({
    required this.sections,
    required this.selectedId,
    required this.onSelect,
  });

  final List<MenuSection> sections;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  @override
  double get minExtent => AppSize.chipsHeader;

  @override
  double get maxExtent => AppSize.chipsHeader;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: AppColors.background,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: MenuSectionChips(
          sections: sections,
          selectedId: selectedId,
          onSelect: onSelect,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(VendorChipsHeader oldDelegate) =>
      oldDelegate.selectedId != selectedId ||
      oldDelegate.sections != sections ||
      oldDelegate.onSelect != onSelect;
}
