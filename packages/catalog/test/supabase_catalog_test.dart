import 'package:catalog/catalog.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway implements CatalogGateway {
  _Gateway({this.cards = const [], this.menu, this.hours = const []});

  final List<Map<String, dynamic>> cards;
  final VendorMenuRows? menu;
  final List<Map<String, dynamic>> hours;
  final List<String?> cardRequests = [];

  /// The point each read asked with. Recorded, because a repository that
  /// accepts the point and drops it before the gateway is the failure this
  /// catches, and recording only the vendor id cannot see it.
  final List<(double?, double?)> pointRequests = [];

  @override
  Future<List<Map<String, dynamic>>> vendorCards({
    String? vendorId,
    double? nearLat,
    double? nearLon,
  }) async {
    cardRequests.add(vendorId);
    pointRequests.add((nearLat, nearLon));
    return [
      for (final c in cards)
        if (vendorId == null || c['vendor_id'] == vendorId) c,
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> vendorTypes() async => [
    {
      'code': 'restaurant',
      'name': {'ar': 'مطعم', 'en': 'Restaurant'},
    },
  ];

  @override
  Future<VendorMenuRows> vendorMenu(String vendorId) async => menu!;

  @override
  Future<List<Map<String, dynamic>>> vendorHours(String vendorId) async =>
      hours;
}

Map<String, dynamic> _card({
  bool open = true,
  bool busy = false,
  String? next,
  num? prep = 20,
  List<Object> categories = const [
    {'ar': 'مشويات', 'en': 'Grills'},
    {'ar': 'مشروبات'},
  ],
  String mode = 'platform_riders',
  String? logo,
  String? cover,
}) => {
  'vendor_id': 'v1',
  'type_code': 'restaurant',
  'name': {'ar': 'أبو طارق'},
  'logo_key': logo,
  'cover_key': cover,
  'is_busy': busy,
  'is_open': open,
  'next_open_local': next,
  'prep_time_min': prep,
  'from_fee': 2500,
  'recent_orders': 7,
  'is_new': true,
  'delivery_mode': mode,
  'category_names': categories,
};

void main() {
  test('a name missing one language falls back to the other', () {
    expect(CatalogMapper.text({'ar': 'شاي'}, 'en'), 'شاي');
    expect(CatalogMapper.text({'en': 'Tea', 'ar': ' '}, 'ar'), 'Tea');
    expect(CatalogMapper.text(null, 'en'), '');
  });

  test('open, busy and closed come from the card, prep time is the ETA', () {
    final open = CatalogMapper.vendor(_card());
    expect(open.status, VendorStatus.open);
    expect(open.etaText, '20');
    expect(open.deliveryFeePiasters, 2500);
    expect(open.fleet, DeliveryFleet.marketak);
    expect(open.recentOrders, 7);
    expect(CatalogMapper.vendor(_card(busy: true)).status, VendorStatus.busy);
    final closed = CatalogMapper.vendor(
      _card(open: false, next: '2026-12-05T07:00:00', mode: 'own_riders'),
    );
    expect(closed.status, VendorStatus.closed);
    // Cairo wall-clock time, parsed with no zone conversion
    expect(closed.opensAt, DateTime(2026, 12, 5, 7));
    expect(closed.fleet, DeliveryFleet.vendor);
  });

  test('the vendor\'s own logo and cover come from the card row', () {
    // a vendor that uploaded both, from the dashboard (0189)
    final branded = CatalogMapper.vendor(
      _card(
        logo: 'brands/v1/logo.jpg',
        cover: 'brands/v1/cover.jpg',
      ),
    );
    expect(branded.logoKey, 'brands/v1/logo.jpg');
    expect(branded.coverKey, 'brands/v1/cover.jpg');

    // a vendor that uploaded nothing keeps both slots empty, which is what
    // every card drew before vendor uploads existed
    final plain = CatalogMapper.vendor(_card());
    expect(plain.logoKey, isNull);
    expect(plain.coverKey, isNull);
  });

  test('the branch point and the distance come from the card row', () {
    // 0228: a branch with a location, and a customer point to measure from
    final row = _card()
      ..['lat'] = 31.1316
      ..['lon'] = 33.7984
      ..['distance_m'] = 1450.5;
    final pinned = CatalogMapper.vendor(row);
    expect(pinned.latitude, 31.1316);
    expect(pinned.longitude, 33.7984);
    expect(pinned.distanceMeters, 1450.5);
    expect(pinned.hasPoint, isTrue);

    // a branch with no location is not a pin, and its distance is null rather
    // than zero: zero is a real coordinate and a real distance
    final unpinned = CatalogMapper.vendor(_card());
    expect(unpinned.latitude, isNull);
    expect(unpinned.longitude, isNull);
    expect(unpinned.distanceMeters, isNull);
    expect(unpinned.hasPoint, isFalse);
  });

  test('one product per variant, id is the variant id, price in piasters', () {
    final products = CatalogMapper.products([
      {
        'id': 'i1',
        'category_id': 'c1',
        'name': {'ar': 'بيتزا', 'en': 'Pizza'},
        'is_available': true,
        'item_variants': [
          {
            'id': 'v-l',
            'label': {'ar': 'كبير'},
            'price': 14000,
            'sort_order': 2,
          },
          {
            'id': 'v-m',
            'label': {'ar': 'وسط'},
            'price': 10000,
            'sort_order': 1,
          },
        ],
      },
      {
        'id': 'i2',
        'name': {'ar': 'كولا'},
        'is_available': false,
        'item_variants': [
          {'id': 'v-c', 'label': {}, 'price': 1500},
        ],
      },
      {
        'id': 'i3',
        'name': {'ar': 'جبنة'},
        'sold_by_weight': true,
      },
    ]);
    expect(products.map((p) => p.id), ['v-m', 'v-l', 'v-c']);
    expect(products[0].pricePiasters, 10000);
    expect(products[0].nameAr, 'بيتزا - وسط');
    expect(products[0].nameEn, 'Pizza - وسط');
    expect(products[0].sectionId, 'c1');
    expect(products[2].nameAr, 'كولا');
    expect(products[2].sectionId, '');
    expect(products[2].soldOut, isTrue);
  });

  test('home lists vendors with type, categories and browse types', () async {
    final repo = SupabaseCatalogRepository(_Gateway(cards: [_card()]));
    final home = await repo.fetchHome();
    expect(home.vendors.single.typeEn, 'Restaurant');
    expect(home.vendors.single.categoriesAr, ['مشويات', 'مشروبات']);
    expect(home.promos, isEmpty);
    expect(home.hero, HomeHeroKind.none);
    // the seam the widget draws from: the real repository turns the
    // vendor_types row into the row's kinds, so home never invents one
    expect(home.vendorKinds.map((k) => k.code), ['restaurant']);
  });

  test('the home read carries the customer point to the gateway', () async {
    final gateway = _Gateway(cards: [_card()]);
    await SupabaseCatalogRepository(gateway).fetchHome(
      nearLat: 31.21,
      nearLon: 34.11,
    );
    expect(gateway.pointRequests, [(31.21, 34.11)]);
  });

  test('a home read with no point asks with none', () async {
    final gateway = _Gateway(cards: [_card()]);
    await SupabaseCatalogRepository(gateway).fetchHome();
    expect(gateway.pointRequests, [(null, null)]);
  });

  test('an empty catalog is an empty home, not an error', () async {
    final home = await SupabaseCatalogRepository(_Gateway()).fetchHome();
    expect(home.vendors, isEmpty);
  });

  test(
    'vendor page carries branch address, phone, sections, products',
    () async {
      final repo = SupabaseCatalogRepository(
        _Gateway(
          cards: [_card()],
          menu: const VendorMenuRows(
            categories: [
              {
                'id': 'c1',
                'name': {'ar': 'بيتزا', 'en': 'Pizza'},
              },
            ],
            items: [
              {
                'id': 'i1',
                'category_id': 'c1',
                'name': {'ar': 'مارجريتا'},
                'item_variants': [
                  {'id': 'v1', 'label': {}, 'price': 9000},
                ],
              },
            ],
            branches: [
              {
                'address': 'شارع السلام',
                'phones': ['0100 123 4567'],
              },
            ],
          ),
        ),
      );
      final page = await repo.fetchVendor('v1');
      // the page carries the address only: the branch's number stays with the
      // vendor and the admin (Ali, 27 Dec), so nothing here reads a phone
      expect(page.addressAr, 'شارع السلام');
      expect(page.sections.single.nameEn, 'Pizza');
      expect(page.products.single.id, 'v1');
    },
  );

  test('the week and a running closure reach the page', () async {
    final repo = SupabaseCatalogRepository(
      _Gateway(
        cards: [_card()],
        menu: const VendorMenuRows(
          categories: [],
          items: [],
          branches: [
            {
              'address': 'El Salam St',
              'address_i18n': {'ar': 'شارع السلام', 'en': 'El Salam St'},
              'phones': ['0100 123 4567', '068 333 4444'],
            },
          ],
        ),
        hours: [
          {
            'branch_id': 'b1',
            'branch_name': {'ar': 'الفرع', 'en': 'Main'},
            'hours': [
              {'weekday': 0, 'opens': '09:00', 'closes': '14:00'},
              {'weekday': 0, 'opens': '17:00', 'closes': '23:00'},
            ],
            'closure': {
              'ends_local': '2026-12-12T18:30:00',
              'reason': {'ar': 'عيد', 'en': 'Holiday'},
            },
          },
        ],
      ),
    );
    final page = await repo.fetchVendor('v1');
    // the Arabic line the vendor wrote, not the one `address` column
    expect(page.addressAr, 'شارع السلام');
    expect(page.addressEn, 'El Salam St');
    expect(page.hours, hasLength(2));
    expect(page.closure?.endsAt, '18:30');
    expect(page.closure?.reason('ar'), 'عيد');
    expect(page.closure?.reason('en'), 'Holiday');
  });

  test('a vendor with two branches names the one the page shows', () async {
    Map<String, dynamic> row(String id, String en, String ar) => {
      'branch_id': id,
      'branch_name': {'ar': ar, 'en': en},
      'hours': [
        {'weekday': 0, 'opens': '09:00', 'closes': '23:00'},
      ],
      'closure': null,
    };
    final repo = SupabaseCatalogRepository(
      _Gateway(
        cards: [_card()],
        menu: const VendorMenuRows(categories: [], items: [], branches: []),
        hours: [row('b1', 'Main', 'الفرع'), row('b2', 'Corniche', 'الكورنيش')],
      ),
    );
    final page = await repo.fetchVendor('v1');
    expect(page.showBranchName, isTrue);
    expect(page.branchNameEn, 'Main');
    expect(page.branchNameAr, 'الفرع');
  });

  test('a closure whose reason is still a JSON string keeps it', () async {
    // 0042 converted branch_closures.reason from text to jsonb keeping the
    // text as a JSON string, so an old closure must not lose its reason
    final closure = CatalogMapper.closure({
      'ends_local': '2026-12-12T18:30:00',
      'reason': 'Holiday',
    });
    expect(closure?.reasonEn, 'Holiday');
    expect(closure?.reasonAr, 'Holiday');
  });

  test('a vendor page asks for its own card, not the whole catalog', () async {
    final gateway = _Gateway(
      cards: [_card()],
      menu: const VendorMenuRows(categories: [], items: [], branches: []),
    );
    await SupabaseCatalogRepository(gateway).fetchVendor('v1');
    expect(gateway.cardRequests, ['v1']);
  });

  test('an unlisted vendor id fails loudly', () async {
    final repo = SupabaseCatalogRepository(_Gateway(cards: [_card()]));
    expect(repo.fetchVendor('nope'), throwsStateError);
  });
}
