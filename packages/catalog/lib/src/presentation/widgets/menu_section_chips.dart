import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/product.dart';
import 'menu_chip_pill.dart';

/// Menu section chips (Ali 52413705's reference: rounded chips replace
/// the v1 underline tabs): All plus one chip per section, horizontally
/// scrollable, with a crimson pill that slides to the selected chip.
///
/// The pill is placed from the selected chip's measured rectangle, so it
/// follows the layout into Arabic instead of being flipped by hand.
class MenuSectionChips extends StatefulWidget {
  const MenuSectionChips({
    required this.sections,
    required this.selectedId,
    required this.onSelect,
    this.counts = const {},
    this.allCount,
    super.key,
  });

  final List<MenuSection> sections;

  /// How many items each section holds, by section id. A section missing from
  /// the map prints its name alone, which is what every chip did before the
  /// counts (26 Dec 2026).
  final Map<String, int> counts;

  /// What the All chip prints; null leaves it a bare word.
  final int? allCount;

  /// Null means All.
  final String? selectedId;

  /// Null selects All.
  final ValueChanged<String?> onSelect;

  @override
  State<MenuSectionChips> createState() => _MenuSectionChipsState();
}

class _MenuSectionChipsState extends State<MenuSectionChips> {
  /// Key for the All chip, which has no section id of its own.
  static const String _allKey = ' all';

  final GlobalKey _rowKey = GlobalKey();
  final Map<String, GlobalKey> _chipKeys = {};
  Rect? _pillRect;

  String get _selectedKey => widget.selectedId ?? _allKey;

  GlobalKey _keyFor(String id) =>
      _chipKeys.putIfAbsent(id, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _measureAfterFrame();
  }

  @override
  void didUpdateWidget(MenuSectionChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    _measureAfterFrame();
  }

  /// The pill can only be placed once the chips have a size, so the measure
  /// runs after layout, once, and only sets state when the rectangle moved.
  void _measureAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final rect = _selectedRect();
      if (rect == null || rect == _pillRect) return;
      setState(() => _pillRect = rect);
    });
  }

  Rect? _selectedRect() {
    final row = _rowKey.currentContext?.findRenderObject() as RenderBox?;
    final chip =
        _chipKeys[_selectedKey]?.currentContext?.findRenderObject()
            as RenderBox?;
    if (row == null || chip == null || !row.hasSize || !chip.hasSize) {
      return null;
    }
    return chip.localToGlobal(Offset.zero, ancestor: row) & chip.size;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;

    Widget chip(String id, String label) {
      final selected = _selectedKey == id;
      return AppChip(
        key: _keyFor(id),
        label: label,
        count: id == _allKey ? widget.allCount : widget.counts[id],
        selected: selected,
        // the pill behind the selected chip is its fill, so no chip paints
        // one; every chip takes the same padding so nothing shifts
        filled: false,
        labelColor: selected ? AppColors.onPrimary : null,
        onSelected: (_) => widget.onSelect(id == _allKey ? null : id),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Stack(
        key: _rowKey,
        children: [
          MenuChipPill(rect: _pillRect),
          Row(
            children: [
              chip(_allKey, l10n.filterAll),
              for (final section in widget.sections) ...[
                const SizedBox(width: AppSpacing.sm),
                chip(section.id, section.name(languageCode)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
