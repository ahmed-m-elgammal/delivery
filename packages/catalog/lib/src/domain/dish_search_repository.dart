import 'dish_hit.dart';

/// Dish search seam: the home search screen only talks to this.
abstract interface class DishSearchRepository {
  /// Dishes whose name, vendor or category matches [query]; open vendors
  /// only when [openOnly]. An empty or one-letter query finds nothing.
  Future<List<DishHit>> search(String query, {bool openOnly = false});
}
