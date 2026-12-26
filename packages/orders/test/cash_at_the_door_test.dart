import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// The cash rules behind the tracking card: which amounts are worth offering
/// for an order total, and what comes back from each.
///
/// The total is always the server's (`orders.total_payable`). These tests pin
/// the arithmetic around it, never a price.
void main() {
  group('cash options for a total', () {
    test('240 EGP offers the exact amount, the next fifty and the next '
        'hundred', () {
      final options = CashAtTheDoor.optionsFor(24000);

      expect(options.map((o) => o.cashPiasters), [24000, 25000, 30000]);
      expect(options.map((o) => o.changePiasters), [0, 1000, 6000]);
      expect(options.map((o) => o.isExact), [true, false, false]);
    });

    test('a total that is already a round hundred offers the exact amount '
        'alone', () {
      // a chip that hands back nothing is the exact chip said twice, so a total
      // that is already the next fifty or the next hundred adds neither
      for (final total in [20000, 30000, 10000, 40000]) {
        final options = CashAtTheDoor.optionsFor(total);
        expect(options, hasLength(1), reason: '$total piasters');
        expect(options.single.isExact, isTrue);
        expect(options.single.cashPiasters, total);
      }
    });

    test('a total that is a round fifty keeps the next hundred', () {
      // 250 is already a fifty, so no fifty chip is added - but 300 still
      // gives fifty back and is worth offering
      final options = CashAtTheDoor.optionsFor(25000);
      expect(options.map((o) => o.cashPiasters), [25000, 30000]);
      expect(options.last.changePiasters, 5000);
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

    test('every option but the exact one brings change back', () {
      for (var total = 1; total <= 50000; total += 137) {
        for (final option in CashAtTheDoor.optionsFor(total)) {
          if (option.isExact) {
            expect(option.cashPiasters, total);
            expect(option.changePiasters, 0);
            continue;
          }
          expect(option.changePiasters, greaterThan(0), reason: 'total $total');
        }
      }
    });

    test('the change is the total taken off the cash handed over', () {
      for (var total = 1; total <= 50000; total += 137) {
        for (final option in CashAtTheDoor.optionsFor(total)) {
          expect(option.changePiasters, option.cashPiasters - total);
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

    test('nothing to pay has no options at all', () {
      expect(CashAtTheDoor.optionsFor(0), isEmpty);
      expect(CashAtTheDoor.optionsFor(-500), isEmpty);
    });
  });
}
