import 'dish_hit.dart';

/// The dishes one vendor turned up in a search, with the vendor's own state
/// beside them.
///
/// Open or closed is a fact about the vendor, not about a dish, so a result
/// list says it once above the vendor's dishes instead of stamping it on every
/// card (field study of Talabat and FAST, Dec 2026).
class DishHitGroup {
  const DishHitGroup({required this.vendorId, required this.hits});

  final String vendorId;

  /// The dishes this vendor matched, best-ranked first, as the server sent
  /// them.
  final List<DishHit> hits;

  /// Every hit carries the vendor's state; the first one is the group's.
  bool get isOpen => hits.first.isOpen;

  String vendorName(String languageCode) =>
      hits.first.vendorName(languageCode);
}

/// [hits] gathered per vendor, keeping the order each vendor first appears in:
/// the server ranks dishes, and a group takes the place of its best-ranked
/// dish rather than sorting the vendors by name.
List<DishHitGroup> groupDishHits(List<DishHit> hits) {
  final order = <String>[];
  final byVendor = <String, List<DishHit>>{};
  for (final hit in hits) {
    final existing = byVendor[hit.vendorId];
    if (existing == null) {
      order.add(hit.vendorId);
      byVendor[hit.vendorId] = [hit];
    } else {
      existing.add(hit);
    }
  }
  return [
    for (final id in order) DishHitGroup(vendorId: id, hits: byVendor[id]!),
  ];
}
