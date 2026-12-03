import 'home_data.dart';
import 'orders_data.dart';

/// How the catalog feature loads its data. The Supabase-backed
/// implementation lands with the catalog data backlog item; the
/// screens depend only on this interface.
abstract interface class CatalogRepository {
  Future<HomeData> fetchHome();

  Future<OrdersData> fetchOrders();
}
