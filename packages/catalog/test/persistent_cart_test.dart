import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore implements CartStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? json) async => value = json;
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
}
