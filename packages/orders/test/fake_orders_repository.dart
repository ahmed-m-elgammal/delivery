import 'package:core/core.dart';
import 'package:orders/orders.dart';

/// Test fixture mirroring wireframe 6-orders (the same values the
/// catalog shell's composition-root fake serves).
class FakeOrdersRepository implements OrdersRepository {
  const FakeOrdersRepository();

  @override
  Future<OrdersData> fetchOrders() => Future.delayed(
        AppDuration.medium,
        () => const OrdersData(
          activeOrder: ActiveOrderSummary(
            displayId: '1042',
            statusEn: 'On the way',
            statusAr: 'في الطريق',
            vendorCount: 2,
            itemCount: 3,
            paymentEn: 'cash on delivery',
            paymentAr: 'الدفع عند الاستلام',
            totalPiasters: 24125,
          ),
          pastOrders: [
            PastOrderSummary(
              vendorNameEn: 'Abu Tarek Restaurant',
              vendorNameAr: 'مطعم أبو طارق',
              dateEn: '28 Nov',
              dateAr: '28 نوفمبر',
              itemCount: 2,
              totalPiasters: 9500,
            ),
            PastOrderSummary(
              vendorNameEn: 'Zaghloul Market',
              vendorNameAr: 'زغلول ماركت',
              dateEn: '21 Nov',
              dateAr: '21 نوفمبر',
              itemCount: 5,
              totalPiasters: 24000,
            ),
            PastOrderSummary(
              vendorNameEn: 'Nour Bakery',
              vendorNameAr: 'مخبز نور',
              dateEn: '14 Nov',
              dateAr: '14 نوفمبر',
              itemCount: 3,
              totalPiasters: 6000,
              noteEn: '1 item was unavailable, refunded in cash',
              noteAr: 'منتج واحد كان مش متوفر، والفلوس اترجعت كاش',
            ),
            PastOrderSummary(
              vendorNameEn: 'Abu Tarek Restaurant',
              vendorNameAr: 'مطعم أبو طارق',
              dateEn: '9 Nov',
              dateAr: '9 نوفمبر',
              itemCount: 2,
              totalPiasters: 9500,
            ),
            PastOrderSummary(
              vendorNameEn: 'Zaghloul Market',
              vendorNameAr: 'زغلول ماركت',
              dateEn: '2 Nov',
              dateAr: '2 نوفمبر',
              itemCount: 4,
              totalPiasters: 18000,
            ),
          ],
        ),
      );
}
