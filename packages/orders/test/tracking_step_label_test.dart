import 'package:flutter_test/flutter_test.dart';
import 'package:orders/l10n/orders_localizations_ar.dart';
import 'package:orders/l10n/orders_localizations_en.dart';
import 'package:orders/orders.dart';
import 'package:orders/src/presentation/order_labels.dart';

OrderStatusStep _step(String code) =>
    OrderStatusStep(code: code, position: 0, textKey: 'order_step_$code');

void main() {
  final locales = <OrdersLocalizations>[
    OrdersLocalizationsEn(),
    OrdersLocalizationsAr(),
  ];

  for (final l10n in locales) {
    test('pickup steps have real labels (${l10n.localeName})', () {
      for (final code in ['ready_for_pickup', 'collected']) {
        final label = trackingStepLabel(l10n, _step(code));
        expect(label, isNot(code));
        expect(label.trim(), isNotEmpty);
      }
    });
  }

  test('an unknown key still falls back to the step code', () {
    expect(trackingStepLabel(locales.first, _step('mystery')), 'mystery');
  });
}
