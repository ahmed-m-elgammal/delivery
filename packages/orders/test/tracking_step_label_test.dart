import 'package:flutter_test/flutter_test.dart';
import 'package:orders/l10n/orders_localizations_ar.dart';
import 'package:orders/l10n/orders_localizations_en.dart';
import 'package:orders/orders.dart';
import 'package:orders/src/presentation/order_labels.dart';

OrderStatusStep _step(String code, String textKey) =>
    OrderStatusStep(code: code, position: 0, textKey: textKey);

void main() {
  final en = OrdersLocalizationsEn();
  final ar = OrdersLocalizationsAr();

  // every code seeded in 0005_status.sql, with its exact labels
  const labels = <String, (String, String)>{
    'placed': ('Placed', 'اتبعت'),
    'accepted': ('Accepted', 'اتقبل'),
    'preparing': ('Preparing', 'بيتحضّر'),
    'ready': ('Ready', 'جاهز'),
    'ready_for_pickup': ('Ready for pickup', 'جاهز للاستلام'),
    'collected': ('Collected', 'اتسلّم من المحل'),
    'picked_up': ('Picked up', 'الطيار استلمه'),
    'on_the_way': ('On the way', 'في الطريق'),
    'delivered': ('Delivered', 'اتسلم'),
  };

  labels.forEach((code, expected) {
    test('database key status.$code shows its real label', () {
      final step = _step(code, 'status.$code');
      expect(trackingStepLabel(en, step), expected.$1);
      expect(trackingStepLabel(ar, step), expected.$2);
    });

    test('fixture key order_step_$code shows the same label', () {
      final step = _step(code, 'order_step_$code');
      expect(trackingStepLabel(en, step), expected.$1);
      expect(trackingStepLabel(ar, step), expected.$2);
    });
  });

  test('cancel and reject steps show their exact labels', () {
    final cancelled = _step('cancelled', 'status.cancelled');
    final rejected = _step('rejected', 'status.rejected');
    expect(trackingStepLabel(en, cancelled), 'Cancelled');
    expect(trackingStepLabel(ar, cancelled), 'اتلغى');
    expect(trackingStepLabel(en, rejected), 'Not accepted by the shop');
    expect(trackingStepLabel(ar, rejected), 'المحل رفضه');
  });

  test('an unknown key falls back to the step code', () {
    expect(
      trackingStepLabel(en, _step('mystery', 'status.mystery')),
      'mystery',
    );
  });
}
