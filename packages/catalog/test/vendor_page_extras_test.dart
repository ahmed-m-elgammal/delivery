import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shop page makes five reads. Two of them are the page - the card and the
/// menu - and three are extras: the type list, the branch line and the hours.
/// On 27 Dec every shop died on that page with one sentence and no way to tell
/// which read had failed; these tests pin the rule that came out of it: an
/// extra that fails costs its own line and nothing else, and a read the page
/// cannot do without fails as itself, named.
class _Gateway implements CatalogGateway {
  _Gateway({
    this.failCards = false,
    this.failMenu = false,
    this.failHours = false,
    this.failTypes = false,
    this.branchError,
  });

  final bool failCards;
  final bool failMenu;
  final bool failHours;
  final bool failTypes;

  /// What the branch read threw, when the test wants it to have failed.
  final Object? branchError;

  @override
  Future<List<Map<String, dynamic>>> vendorCards({
    String? vendorId,
    double? nearLat,
    double? nearLon,
  }) async {
    if (failCards) throw StateError('the card read failed');
    return [
      {
        'vendor_id': 'v1',
        'type_code': 'restaurant',
        'name': {'ar': 'مطعم', 'en': 'A Shop'},
        'is_open': true,
        'is_busy': false,
        'prep_time_min': 20,
        'from_fee': 1000,
        'category_names': const [],
        'delivery_mode': 'platform_riders',
        'recent_orders': 0,
        'is_new': false,
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> vendorTypes() async {
    if (failTypes) throw StateError('the type read failed');
    return const [
      {
        'code': 'restaurant',
        'name': {'ar': 'مطعم', 'en': 'Restaurant'},
      },
    ];
  }

  @override
  Future<VendorMenuRows> vendorMenu(String vendorId) async {
    if (failMenu) throw StateError('the menu read failed');
    return VendorMenuRows(
      categories: const [],
      items: const [],
      branches: const [],
      branchError: branchError,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> vendorHours(String vendorId) async {
    if (failHours) throw StateError('the hours read failed');
    return const [];
  }
}

void main() {
  test('a shop whose hours read failed still opens, without hours', () async {
    final page = await SupabaseCatalogRepository(
      _Gateway(failHours: true),
    ).fetchVendor('v1');
    expect(page.vendor.nameEn, 'A Shop');
    expect(page.hours, isEmpty);
  });

  test('a shop whose type read failed still opens, without its categories', () async {
    // the type list only labels the card: a shop with no label still has a name
    // and a menu, and taking the page down for it is how one slow read turns
    // into "couldn't load" on every shop
    final page = await SupabaseCatalogRepository(
      _Gateway(failTypes: true),
    ).fetchVendor('v1');
    expect(page.vendor.nameEn, 'A Shop');
    expect(page.vendor.categories('en'), isEmpty);
  });

  test('a branch read that failed reaches the page as a failed read', () async {
    final page = await SupabaseCatalogRepository(
      _Gateway(branchError: StateError('the branch read failed')),
    ).fetchVendor('v1');
    // the address is missing because the read failed, not because the vendor
    // has none, and the page has to be able to say which
    expect(page.branchUnavailable, isTrue);
    expect(page.branchError, isA<StateError>());
  });

  test('a menu that failed is a page failure, and it says it was the menu', () async {
    final read = SupabaseCatalogRepository(_Gateway(failMenu: true))
        .fetchVendor('v1');
    await expectLater(
      read,
      throwsA(
        isA<VendorPageReadFailure>().having((f) => f.read, 'read', 'menu'),
      ),
    );
  });

  test('a card that failed is a page failure, and it says it was the card', () async {
    final read = SupabaseCatalogRepository(_Gateway(failCards: true))
        .fetchVendor('v1');
    await expectLater(
      read,
      throwsA(
        isA<VendorPageReadFailure>().having((f) => f.read, 'read', 'card'),
      ),
    );
  });
}
