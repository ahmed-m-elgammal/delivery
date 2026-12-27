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
    this.counts = const {},
    this.allCount,
  });

  final List<MenuSection> sections;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  /// What each chip prints beside its name, and what All prints: the menu the
  /// page has already loaded, counted in the view model.
  final Map<String, int> counts;
  final int? allCount;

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
          counts: counts,
          allCount: allCount,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(VendorChipsHeader oldDelegate) =>
      oldDelegate.selectedId != selectedId ||
      oldDelegate.sections != sections ||
      oldDelegate.onSelect != onSelect ||
      oldDelegate.allCount != allCount ||
      !identical(oldDelegate.counts, counts);
}
