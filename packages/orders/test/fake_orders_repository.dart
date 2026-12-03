import 'package:core/core.dart';
import 'package:orders/orders.dart';

/// Test fixture mirroring wireframe 6-orders (the same values the
/// catalog shell's composition-root fake serves).
class FakeOrdersRepository implements OrdersRepository {
  const FakeOrdersRepository();

  @override
  Future<OrdersData> fetchOrders() => Future.delayed(
    AppDuration.medium,
    () => OrdersData(
      activeOrder: ActiveOrderSummary(
        displayId: '1042',
        status: OrderStatus.onTheWay,
        vendorCount: 2,
        itemCount: 3,
        payment: PaymentMethod.cashOnDelivery,
        totalPiasters: 24125,
      ),
      pastOrders: [
        PastOrderSummary(
          vendorNameEn: 'Abu Tarek Restaurant',
          vendorNameAr: 'مطعم أبو طارق',
          date: DateTime(2025, 11, 28),
          itemCount: 2,
          totalPiasters: 9500,
        ),
        PastOrderSummary(
          vendorNameEn: 'Zaghloul Market',
          vendorNameAr: 'زغلول ماركت',
          date: DateTime(2025, 11, 21),
          itemCount: 5,
          totalPiasters: 24000,
        ),
        PastOrderSummary(
          vendorNameEn: 'Nour Bakery',
          vendorNameAr: 'مخبز نور',
          date: DateTime(2025, 11, 14),
          itemCount: 3,
          totalPiasters: 6000,
          noteEn: '1 item was unavailable, refunded in cash',
          noteAr: 'منتج واحد كان مش متوفر، والفلوس اترجعت كاش',
        ),
        PastOrderSummary(
          vendorNameEn: 'Abu Tarek Restaurant',
          vendorNameAr: 'مطعم أبو طارق',
          date: DateTime(2025, 11, 9),
          itemCount: 2,
          totalPiasters: 9500,
        ),
        PastOrderSummary(
          vendorNameEn: 'Zaghloul Market',
          vendorNameAr: 'زغلول ماركت',
          date: DateTime(2025, 11, 2),
          itemCount: 4,
          totalPiasters: 18000,
        ),
      ],
    ),
  );
}
