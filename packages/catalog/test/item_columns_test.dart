import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// The select the customer menu sends has to name columns that exist. One that
/// does not makes PostgREST refuse the whole read ("column ... does not exist"),
/// so the vendor page has no items at all: 15 Dec 2026, the group embed asked
/// option_groups for a sort_order it never had.
void main() {
  test('the option_groups embed names only columns option_groups has', () {
    // option_groups is id, vendor_id, name, kind, min_select, max_select,
    // created_at, updated_at (supabase/migrations/0004_catalog.sql:62-71)
    const columns = 'id, name, kind, min_select, max_select';
    // the group embed follows the link row, item_option_groups(...)
    final start = itemColumns.indexOf(' option_groups(');
    expect(start, greaterThan(-1), reason: 'the item select embeds its groups');
    final rest = itemColumns.substring(start + ' option_groups('.length);
    final end = rest.indexOf('options(');
    expect(end, greaterThan(-1), reason: 'the group embed carries its options');
    expect(rest.substring(0, end), startsWith(columns));
  });

  test('an item keeps its group order on the link row', () {
    // item_option_groups.sort_order (0004:75-80) is the order one item shows
    // its groups in, and it is the only one: CatalogMapper.optionGroups sorts
    // the link rows, never the groups
    expect(
      itemColumns,
      contains('item_option_groups(sort_order, option_groups('),
    );
  });

  test('the item select embeds what the mapper reads', () {
    for (final embed in [
      'item_variants(',
      'option_variant_prices(variant_id, price)',
      'is_available',
      'sold_by_weight',
      'image_key',
    ]) {
      expect(itemColumns, contains(embed));
    }
  });
}
