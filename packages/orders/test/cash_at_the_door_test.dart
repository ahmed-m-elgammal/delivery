import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// The cash rules behind the tracking card: which notes are worth offering for
/// an order total.
///
/// The total is always the server's (`orders.total_payable`). These tests pin the
/// rounding around it, never a price - and never a change figure, because the app
/// does not know the rider's float and must not promise one.
void main() {
  group('cash options for a total', () {
    test('240 EGP offers the exact amount, the next fifty and the next '
        'hundred', () {
      final options = CashAtTheDoor.optionsFor(24000);

      expect(options.map((o) => o.cashPiasters), [24000, 25000, 30000]);
      expect(options.map((o) => o.isExact), [true, false, false]);
    });

    test('a total that is already a round hundred offers the exact amount '
        'alone', () {
      // an amount that is the total already is the exact chip said twice
      for (final total in [20000, 30000, 10000, 40000]) {
        final options = CashAtTheDoor.optionsFor(total);
        expect(options, hasLength(1), reason: '$total piasters');
        expect(options.single.isExact, isTrue);
        expect(options.single.cashPiasters, total);
      }
    });

    test('a total that is a round fifty keeps the next hundred', () {
      // 250 is already a fifty, so no fifty chip is added - but 300 is a note
      // a customer might hand over
      final options = CashAtTheDoor.optionsFor(25000);
      expect(options.map((o) => o.cashPiasters), [25000, 30000]);
    });

    test('no option ever asks for less than the total', () {
      for (var total = 1; total <= 50000; total += 137) {
        for (final option in CashAtTheDoor.optionsFor(total)) {
          expect(
            option.cashPiasters,
            greaterThanOrEqualTo(total),
            reason: 'total $total',
          );
        }
      }
    });

    test('two options never ask for the same cash twice', () {
      for (var total = 1; total <= 50000; total += 137) {
        final cashes = CashAtTheDoor.optionsFor(
          total,
        ).map((o) => o.cashPiasters).toList();
        expect(cashes.toSet(), hasLength(cashes.length), reason: 'total $total');
      }
    });

    test('the same amount is the same option, so a chip can draw as chosen', () {
      // the view model builds the list and the widget asks which entry is
      // chosen; without value equality that question answered -1 and the chip
      // never lit up
      const one = CashPaymentOption(cashPiasters: 25000, isExact: false);
      const two = CashPaymentOption(cashPiasters: 25000, isExact: false);
      expect(one, two);
      expect(one.hashCode, two.hashCode);
      expect(one, isNot(const CashPaymentOption(cashPiasters: 25000, isExact: true)));
    });

    test('nothing to pay has no options at all', () {
      expect(CashAtTheDoor.optionsFor(0), isEmpty);
      expect(CashAtTheDoor.optionsFor(-500), isEmpty);
    });
  });
}
