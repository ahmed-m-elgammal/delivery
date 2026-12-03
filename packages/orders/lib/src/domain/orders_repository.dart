import 'orders_data.dart';

/// How the orders feature loads its data. The Supabase-backed
/// implementation lands with the orders data backlog item; the screen
/// depends only on this interface (MVVM audit A1 extraction).
abstract interface class OrdersRepository {
  Future<OrdersData> fetchOrders();
}
