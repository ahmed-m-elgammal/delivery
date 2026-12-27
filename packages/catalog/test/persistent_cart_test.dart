import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore implements CartStore {
  String? value;

  /// When true every write fails, the way a full disk does.
  bool failing = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? json) async {
    if (failing) throw StateError('the disk is full');
    value = json;
  }
}

void main() {
  const catalog = FakeCatalogRepository();

  Future<PersistentCartRepository> filled(_MemoryStore store) async {
    final data = await catalog.fetchVendor('abu-tarek');
    final cart = PersistentCartRepository(store: store)
      ..addItem(data.vendor, data.products[0])
      ..addItem(data.vendor, data.products[0])
      ..addItem(data.vendor, data.products[1]);
    await Future<void>.delayed(Duration.zero);
    return cart;
  }

  test('changes are saved and come back after a restart', () async {
    final store = _MemoryStore();
    final first = await filled(store);
    expect(store.value, isNotNull);
    final second = PersistentCartRepository(store: store);
    await second.restore(catalog);
    expect(second.cart.value.itemCount, 3);
    expect(second.cart.value.totalPiasters, first.cart.value.totalPiasters);
  });

  test('clearing the cart clears what is saved', () async {
    final store = _MemoryStore();
    final cart = await filled(store);
    cart.clear();
    await Future<void>.delayed(Duration.zero);
    expect(store.value, isNull);
    final again = PersistentCartRepository(store: store);
    await again.restore(catalog);
    expect(again.cart.value.itemCount, 0);
  });

  test('a clear that could not reach the device says so, and can be retried', () async {
    // the lines are gone from the screen either way. What did not happen is the
    // device copy, and without saying so the cart the customer emptied comes
    // back on the next launch with nothing on screen to explain it
    final store = _MemoryStore();
    final cart = await filled(store);
    final saved = store.value;
    store.failing = true;
    cart.clear();
    await Future<void>.delayed(Duration.zero);
    expect(cart.cart.value.itemCount, 0);
    expect(store.value, saved);
    expect(cart.storeFailure.value, isA<StateError>());

    // the retry writes the empty cart the moment the device takes it
    store.failing = false;
    cart.clear();
    await Future<void>.delayed(Duration.zero);
    expect(store.value, isNull);
    expect(cart.storeFailure.value, isNull);
  });

  test('items that are gone from the menu are dropped', () async {
    final store = _MemoryStore()
      ..value = '[{"v":"abu-tarek","p":"nope","q":2}]';
    final cart = PersistentCartRepository(store: store);
    await cart.restore(catalog);
    expect(cart.cart.value.itemCount, 0);
  });

  test('a corrupt store gives an empty cart, not a crash', () async {
    final store = _MemoryStore()..value = 'not json';
    final cart = PersistentCartRepository(store: store);
    await cart.restore(catalog);
    expect(cart.cart.value.itemCount, 0);
  });

  test('the chosen time is saved with the cart and comes back', () async {
    // 0352: the cart survived a kill and the time did not, so the customer
    // picked 19:00, reopened the app, and the order went in for now.
    final store = _MemoryStore();
    final slot = DateTime(2031, 12, 26, 19);
    final first = await filled(store);
    await first.saveSlot(slot);

    final second = PersistentCartRepository(store: store);
    await second.restore(catalog);
    expect(second.savedSlot, slot);
    expect(second.cart.value.itemCount, 3);
  });

  test('a cart saved before the time was kept still reads', () async {
    // the store held a bare list of lines until 27 Dec: an upgrade must not
    // read that as a corrupt cart
    final store = _MemoryStore()
      ..value = '[{"v":"abu-tarek","p":"chicken-shawarma","q":2}]';
    final cart = PersistentCartRepository(store: store);
    await cart.restore(catalog);
    expect(cart.cart.value.itemCount, 2);
    expect(cart.savedSlot, isNull);
  });

  test('clearing the cart forgets the time it was for', () async {
    final store = _MemoryStore();
    final cart = await filled(store);
    await cart.saveSlot(DateTime(2031, 12, 26, 19));
    cart.clear();
    await Future<void>.delayed(Duration.zero);
    expect(cart.savedSlot, isNull);
    expect(store.value, isNull);
  });

  test('a time with no cart left is not a checkout', () async {
    final store = _MemoryStore()
      ..value =
          '{"lines":[{"v":"abu-tarek","p":"nope","q":2}],'
          '"slot":"2031-12-26T19:00:00.000"}';
    final cart = PersistentCartRepository(store: store);
    await cart.restore(catalog);
    expect(cart.cart.value.itemCount, 0);
    expect(cart.savedSlot, isNull);
  });
}
