import 'package:cart/cart.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What Order again says, and which reason it names. The defect this pins: a
/// cart at its vendor cap added nothing, and the customer was told the items
/// were unavailable, which blames the menu for a limit of the cart.
void main() {
  final en = lookupCartLocalizations(const Locale('en'));
  final ar = lookupCartLocalizations(const Locale('ar'));

  test('the vendor cap is named as the cap, never as the menu', () {
    // every line left out because the cart holds one shop: nothing added
    const result = ReorderResult(added: 0, skipped: 0, skippedVendors: 6);
    final told = reorderMessage(result, 1, en)!;

    expect(told, contains('6 items'));
    expect(
      told,
      isNot(en.reorderNothing),
      reason: 'the items are on the menu; the cart is what stopped it',
    );
  });

  test('the cap reads as one shop or two, never "1 shops"', () {
    // the cap is 1 in the common case, so this is the line most customers read
    const over = ReorderResult(added: 0, skipped: 0, skippedVendors: 6);

    expect(reorderMessage(over, 1, en), contains('up to 1 shop.'));
    expect(reorderMessage(over, 1, en), isNot(contains('1 shops')));
    expect(reorderMessage(over, 2, en), contains('up to 2 shops.'));
    // Arabic carries its own plural for the same two numbers
    expect(reorderMessage(over, 1, ar), contains('حتى متجر واحد.'));
    expect(reorderMessage(over, 2, ar), contains('حتى متجرين.'));
  });

  test('a menu that lost the items still says so', () {
    const result = ReorderResult(added: 0, skipped: 3);
    expect(reorderMessage(result, 3, en), en.reorderSkipped(3));
  });

  test('both reasons are named when both applied', () {
    const result = ReorderResult(added: 0, skipped: 2, skippedVendors: 4);
    final told = reorderMessage(result, 1, en)!;

    expect(told, contains(en.reorderSkipped(2)));
    expect(told, contains(en.reorderSkippedVendors(4, 1)));
    expect(told.split('\n'), hasLength(2));
  });

  test('nothing went in and nothing was skipped: the generic line', () {
    // a past order whose lines cannot be rebuilt at all
    const result = ReorderResult(added: 0, skipped: 0);
    expect(reorderMessage(result, 3, en), en.reorderNothing);
  });

  test('everything went in: nothing to say', () {
    const result = ReorderResult(added: 2, skipped: 0);
    expect(reorderMessage(result, 3, en), isNull);
  });

  test('the cap line is the Arabic one too', () {
    const result = ReorderResult(added: 0, skipped: 0, skippedVendors: 6);
    expect(reorderMessage(result, 1, ar), ar.reorderSkippedVendors(6, 1));
  });
}
