import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// `order_estimate` (0220) sends whole minutes and one sentence per language,
/// and nothing at all when there is nothing to estimate.
void main() {
  test('the sentences come from the server, one per language', () {
    final estimate = OrderEstimate.fromJson({
      'minutes': 36,
      'en': 'About 36 min',
      'ar': 'حوالي 36 دقيقة',
    });
    expect(estimate.minutes, 36);
    expect(estimate.inLanguage('en'), 'About 36 min');
    expect(estimate.inLanguage('ar'), 'حوالي 36 دقيقة');
    expect(estimate.isEmpty, isFalse);
  });

  test('nothing to estimate is empty, never a zero', () {
    final estimate = OrderEstimate.fromJson({
      'minutes': null,
      'en': null,
      'ar': null,
    });
    expect(estimate.isEmpty, isTrue);
    expect(estimate.minutes, isNull);
    expect(estimate.inLanguage('en'), isNull);
    // the constant a caller with no read in hand passes: no row, no number
    expect(OrderEstimate.none.inLanguage('ar'), isNull);
    expect(OrderEstimate.none.isEmpty, isTrue);
  });

  test('a blank sentence is nothing said', () {
    final estimate = OrderEstimate.fromJson({
      'minutes': 4,
      'en': '   ',
      'ar': '',
    });
    expect(estimate.en, isNull);
    expect(estimate.ar, isNull);
    expect(estimate.isEmpty, isTrue);
  });

  test('a missing field reads as nothing rather than throwing', () {
    final estimate = OrderEstimate.fromJson(const {});
    expect(estimate.isEmpty, isTrue);
    expect(estimate.minutes, isNull);
  });
}
