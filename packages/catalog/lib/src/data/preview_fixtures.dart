import '../domain/cart_repository.dart';
import '../domain/item_options.dart';
import '../domain/item_pricing.dart';
import '../domain/product.dart';

/// A shawarma sold with choices, for the item page's previews and tests: one
/// required single-answer group and one optional multi-answer group.
const previewShawarma = Product(
  id: 'chicken-shawarma-large',
  nameEn: 'Chicken shawarma - Large',
  nameAr: 'شاورما فراخ - كبير',
  sectionId: 'popular',
  pricePiasters: 7000,
  descriptionEn:
      'Marinated chicken, garlic sauce and pickles in fresh baladi bread, '
      'wrapped to order.',
  descriptionAr: 'فراخ متبلة مع ثومية ومخلل في عيش بلدي طازة، بتتعمل على الطلب.',
  optionGroups: [
    ItemOptionGroup(
      id: 'preview-bread',
      nameEn: 'Bread',
      nameAr: 'العيش',
      kind: ItemOptionKind.single,
      minSelect: 1,
      maxSelect: 1,
      options: [
        ItemOption(
          id: 'preview-baladi',
          nameEn: 'Baladi bread',
          nameAr: 'عيش بلدي',
          pricePiasters: 0,
        ),
        ItemOption(
          id: 'preview-saj',
          nameEn: 'Saj bread',
          nameAr: 'عيش صاج',
          pricePiasters: 500,
        ),
      ],
    ),
    ItemOptionGroup(
      id: 'preview-extras',
      nameEn: 'Extras',
      nameAr: 'إضافات',
      kind: ItemOptionKind.multiple,
      minSelect: 0,
      maxSelect: 3,
      options: [
        ItemOption(
          id: 'preview-cheese',
          nameEn: 'Extra cheese',
          nameAr: 'جبنة زيادة',
          pricePiasters: 700,
        ),
        ItemOption(
          id: 'preview-garlic',
          nameEn: 'Extra garlic sauce',
          nameAr: 'ثومية زيادة',
          pricePiasters: 300,
        ),
        ItemOption(
          id: 'preview-spicy',
          nameEn: 'Spicy',
          nameAr: 'حار',
          pricePiasters: 0,
        ),
        ItemOption(
          id: 'preview-pickles',
          nameEn: 'No pickles',
          nameAr: 'من غير مخلل',
          pricePiasters: 0,
        ),
      ],
    ),
  ],
);

/// A stand-in for `price_item_line` on a build with no backend: the variant's
/// price plus the chosen add-ons, times the quantity, and the same refusal the
/// server gives a required group with no answer.
///
/// It exists for the previews and the widget tests. The real pricing rules live
/// in the database (0164) and are tested there; nothing in the app uses this.
class PreviewPricing implements ItemPricing {
  const PreviewPricing({this.product = previewShawarma});

  final Product product;

  @override
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
    String? weightOptionId,
  }) async {
    final chosen = <ChosenOption>[];
    for (final group in product.optionGroups) {
      final mine = [
        for (final option in group.options)
          if (optionIds.contains(option.id)) option,
      ];
      if (mine.length < group.minSelect) {
        throw const ItemPriceFailure('price_item_line:group_min');
      }
      for (final option in mine) {
        chosen.add(
          ChosenOption(
            id: option.id,
            nameEn: option.nameEn,
            nameAr: option.nameAr,
            pricePiasters: option.pricePiasters,
          ),
        );
      }
    }
    final addOn = chosen.fold(0, (sum, option) => sum + option.pricePiasters);
    final unit = product.pricePiasters + addOn;
    return ItemLinePrice(
      unitPricePiasters: unit,
      basePricePiasters: product.pricePiasters,
      optionsTotalPiasters: addOn,
      options: chosen,
      quantity: quantity,
      lineTotalPiasters: unit * quantity,
    );
  }
}
