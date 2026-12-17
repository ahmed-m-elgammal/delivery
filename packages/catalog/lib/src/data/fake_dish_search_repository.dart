import '../domain/catalog_repository.dart';
import '../domain/dish_hit.dart';
import '../domain/dish_search_repository.dart';
import '../domain/search_text.dart';
import '../domain/vendor.dart';
import 'fake_catalog_repository.dart';

/// Demo-build search over the fixture vendors and their menus, with the
/// same letter folding and every-word rule as the database.
class FakeDishSearchRepository implements DishSearchRepository {
  const FakeDishSearchRepository({
    this.catalog = const FakeCatalogRepository(),
  });

  final CatalogRepository catalog;

  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) async {
    final norm = searchNorm(query.trim());
    if (norm.length < 2) return const [];
    final words = norm.split(RegExp(r'\s+'));
    final home = await catalog.fetchHome();
    final hits = <DishHit>[];
    for (final vendor in home.vendors) {
      final isOpen = vendor.status != VendorStatus.closed;
      if (openOnly && !isOpen) continue;
      final page = await catalog.fetchVendor(vendor.id);
      for (final p in page.products.where((p) => !p.soldOut)) {
        final text = searchNorm(
          '${p.nameEn} ${p.nameAr} ${vendor.nameEn} ${vendor.nameAr}',
        );
        if (!words.every(text.contains)) continue;
        hits.add(
          DishHit(
            itemId: p.id,
            variantId: p.id,
            vendorId: vendor.id,
            nameEn: p.nameEn,
            nameAr: p.nameAr,
            vendorNameEn: vendor.nameEn,
            vendorNameAr: vendor.nameAr,
            pricePiasters: p.pricePiasters,
            isOpen: isOpen,
            imageKey: p.imageKey,
          ),
        );
      }
    }
    hits.sort((a, b) {
      if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
      return a.pricePiasters.compareTo(b.pricePiasters);
    });
    return hits.take(30).toList();
  }
}
