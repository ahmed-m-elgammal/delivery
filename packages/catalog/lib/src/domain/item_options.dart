import 'package:flutter/foundation.dart';

/// How many answers an option group takes. The database stores it as
/// `option_groups.kind` (0004): 'choice' is one answer, 'extra' is any number
/// up to the group's max.
enum ItemOptionKind {
  single('choice'),
  multiple('extra');

  const ItemOptionKind(this.wire);

  /// The value the backend stores; never shown to the customer.
  final String wire;

  static ItemOptionKind fromWire(String? wire) =>
      wire == 'extra' ? ItemOptionKind.multiple : ItemOptionKind.single;
}

/// One choice inside a group: "Cheese +5", "Medium +0".
///
/// [pricePiasters] is the ADD-ON for the variant the customer picked, already
/// resolved by the server: the catalog read carries the variant override where
/// there is one (option_variant_prices), so the figure shown beside the choice
/// is the figure the server will charge. The app never adds it to anything.
@immutable
class ItemOption {
  const ItemOption({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.pricePiasters,
    this.isAvailable = true,
  });

  final String id;
  final String nameEn;
  final String nameAr;

  /// Integer piasters added to the variant price, zero or more (0004).
  final int pricePiasters;

  /// False when the vendor switched this choice off; the screen shows it
  /// disabled rather than hiding it, so the menu does not look like it changed.
  final bool isAvailable;

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

/// A set of choices attached to an item: "Extras" (any two), "How it is
/// cooked" (one), "Size of the box" (one, required).
@immutable
class ItemOptionGroup {
  const ItemOptionGroup({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.kind,
    required this.options,
    this.minSelect = 0,
    this.maxSelect,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final ItemOptionKind kind;
  final List<ItemOption> options;

  /// How many the customer must choose; 0 means the group is optional.
  final int minSelect;

  /// How many the customer may choose; null means no limit.
  final int? maxSelect;

  String name(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;

  /// The customer has to answer this group before the item can be added.
  bool get isRequired => minSelect > 0;

  /// The most this group accepts, with a single-answer group capped at one even
  /// when the vendor left max_select open (the server does the same, 0163).
  int get limit {
    if (kind == ItemOptionKind.single) return 1;
    return maxSelect ?? options.length;
  }

  /// True when one more choice would exceed [limit].
  bool isFull(int selectedCount) => selectedCount >= limit;

  /// The options a customer may actually pick: a switched-off choice is drawn
  /// but never selectable.
  List<ItemOption> get selectable =>
      [for (final option in options) if (option.isAvailable) option];
}
