import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// The chosen time belongs to the cart, not to the screen (0352, 27 Dec).
///
/// The cart survived a kill and the time did not: the customer picked 19:00,
/// Android reclaimed the app, they reopened it and the row read "now". If they
/// did not notice, the order went in for now and the food was cooked at 19:05
/// for a customer who was not home. These are the tests that can tell the
/// difference: they fail on the build where only the lines are kept.
void main() {
  final now = DateTime(2031, 12, 26, 18, 7);
  final slot = DateTime(2031, 12, 26, 19);

  Future<CartViewModel> build(InMemoryCartRepository repo) async {
    final vm = CartViewModel(
      cartRepository: repo,
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: FixtureQuoteSource(repo),
      clock: () => now,
    );
    await pumpEventQueue();
    return vm;
  }

  test('a chosen time comes back with the cart', () async {
    final repo = InMemoryCartRepository.fixture();
    await repo.saveSlot(slot);
    final vm = await build(repo);

    expect(vm.scheduledFor, slot);
    expect(vm.schedule.droppedOnRestore, isFalse);
  });

  test('a time that has gone is dropped, said, and forgotten', () async {
    final repo = InMemoryCartRepository.fixture();
    await repo.saveSlot(DateTime(2031, 12, 26, 17));
    final vm = await build(repo);

    // the row reads "now" again, and the customer is told rather than left to
    // find out when the food arrives for a time they are not there for
    expect(vm.scheduledFor, isNull);
    expect(vm.schedule.droppedOnRestore, isTrue);

    await pumpEventQueue();
    // and it is not left in the store to be dropped again on every launch
    expect(repo.savedSlot, isNull);
  });

  test('choosing a time saves it with the cart', () async {
    final repo = InMemoryCartRepository.fixture();
    final vm = await build(repo);
    expect(repo.savedSlot, isNull);

    vm.setScheduledFor(slot);
    await pumpEventQueue();
    expect(repo.savedSlot, slot);
  });

  test('going back to now forgets the time', () async {
    final repo = InMemoryCartRepository.fixture();
    final vm = await build(repo);

    vm.setScheduledFor(slot);
    await pumpEventQueue();
    expect(repo.savedSlot, slot);

    vm.setScheduledFor(null);
    await pumpEventQueue();
    expect(repo.savedSlot, isNull);
  });
}
