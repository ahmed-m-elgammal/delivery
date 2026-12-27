import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/data/home_cache_json.dart';
import 'package:catalog/src/presentation/home_body.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Idea 11 (26 Dec 2026): with no signal, home keeps the shops it last read,
/// says how old they are, and offers Call on each card. Nothing here is a new
/// source of truth: the shops are the customer's own last read, and the banner
/// says so instead of pretending they are fresh.

/// A catalog whose read always fails, the way a phone with no signal does.
class _Offline extends CatalogRepository {
  const _Offline();

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) =>
      throw const OfflineFailure();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) =>
      throw const OfflineFailure();
}

class _Addressless extends CatalogRepository {
  const _Addressless();

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) async =>
      HomeData(
        addressEn: '',
        addressAr: '',
        cartItemCount: 0,
        activeOrder: null,
        lastOrder: null,
        promos: const [],
        vendorKinds: const [
      VendorKind(
        code: 'restaurant',
        codes: ['restaurant'],
        nameEn: 'Restaurants',
        nameAr: 'مطاعم',
      ),
    ],
    vendors: [_vendor()],
      );

  @override
  Future<VendorPageData> fetchVendor(String vendorId) =>
      throw const OfflineFailure();
}

class _PendingHomeCache implements HomeCache {
  final writeStarted = Completer<void>();
  final finishWrite = Completer<void>();

  @override
  Future<CachedHome?> read() async => null;

  @override
  Future<void> write(HomeData data, DateTime at, {String? addressLine}) {
    if (!writeStarted.isCompleted) writeStarted.complete();
    return finishWrite.future;
  }

  @override
  Future<void> clear() async {}
}

/// The failure the app's own offline check recognises.
class OfflineFailure implements Exception {
  const OfflineFailure();
}

Vendor _vendor({List<String> phones = const ['0100 123 4567']}) => Vendor(
  id: 'abu-tarek',
  nameEn: 'Abu Tarek Restaurant',
  nameAr: 'مطعم أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  typeCode: 'restaurant',
  etaMinMinutes: 25,
  etaMaxMinutes: 35,
  deliveryFeePiasters: 1500,
  status: VendorStatus.open,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
  categoriesEn: const ['Falafel', 'Grills'],
  categoriesAr: const ['فلافل', 'مشويات'],
  fleet: DeliveryFleet.marketak,
  branchPhones: phones,
  distanceMeters: 1200,
);

HomeData _home() => HomeData(
  addressEn: 'El Salam St',
  addressAr: 'شارع السلام',
  cartItemCount: 2,
  activeOrder: const ActiveOrderSummary(
    displayId: '1042',
    statusCode: 'preparing',
    vendorCount: 1,
    itemCount: 2,
    payment: PaymentMethod.cashOnDelivery,
  ),
  lastOrder: null,
  promos: const [
    Promo(
      badgeEn: 'Offer',
      badgeAr: 'عرض',
      titleEn: 'Lunch deal',
      titleAr: 'عرض الغداء',
      subtitleEn: 'Save on lunch',
      subtitleAr: 'وفر في الغداء',
    ),
  ],
  vendorKinds: const [
    VendorKind(
      code: 'restaurant',
      codes: ['restaurant'],
      nameEn: 'Restaurants',
      nameAr: 'مطاعم',
    ),
  ],
  vendors: [_vendor()],
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the cache keeps the shops the customer could already see', () async {
    const cache = PrefsHomeCache();
    await cache.write(_home(), DateTime(2026, 12, 26, 14));
    final kept = await cache.read();
    expect(kept, isNotNull);
    expect(kept!.at, DateTime(2026, 12, 26, 14));
    expect(kept.data.address('en'), 'El Salam St');
    final vendor = kept.data.vendors.single;
    expect(vendor.name('ar'), 'مطعم أبو طارق');
    expect(vendor.deliveryFeePiasters, 1500);
    expect(vendor.status, VendorStatus.open);
    expect(vendor.branchPhones, ['0100 123 4567']);
    expect(vendor.distanceMeters, 1200);
    // the parts an offline home must not invent
    expect(kept.data.promos, isEmpty);
    expect(kept.data.activeOrder, isNull);
    expect(kept.data.vendorKinds.single.code, 'restaurant');
    expect(kept.data.vendorKinds.single.codes, ['restaurant']);
  });

  test('an older or malformed browse row does not break cache decoding', () {
    final decoded = HomeCacheJson.decode({
      'at': '2026-12-26T14:00:00.000',
      'vendors': [],
      'vendorKinds': [
        null,
        {'code': 'restaurant', 'codes': 'restaurant'},
      ],
    });

    expect(decoded, isNotNull);
    expect(decoded!.$1.vendorKinds, isEmpty);
  });

  test(
    'a separately loaded address stays with the shops for offline home',
    () async {
      const cache = PrefsHomeCache();
      final live = HomeViewModel(
        repository: const _Addressless(),
        addressLoader: () async => 'El Salam St, Al Arish',
        cache: cache,
      );
      await live.load();
      expect((await cache.read())?.addressLine, 'El Salam St, Al Arish');

      final offline = HomeViewModel(repository: const _Offline(), cache: cache);
      await offline.load();
      expect(offline.addressLine, 'El Salam St, Al Arish');
    },
  );

  test('live home notifies before a local cache write finishes', () async {
    final cache = _PendingHomeCache();
    final vm = HomeViewModel(repository: const _Addressless(), cache: cache);
    var notified = false;
    vm.addListener(() => notified = true);

    final loading = vm.load();
    await cache.writeStarted.future;
    expect(vm.data, isNotNull);
    expect(notified, isTrue);

    cache.finishWrite.complete();
    await loading;
    vm.dispose();
  });

  test('clear removes the saved home and its address line', () async {
    const cache = PrefsHomeCache();
    await cache.write(
      _home(),
      DateTime(2026, 12, 26, 14),
      addressLine: 'El Salam St',
    );
    await cache.clear();
    expect(await cache.read(), isNull);
  });

  test('a read that lands is kept for the next time the signal goes', () async {
    const cache = PrefsHomeCache();
    final vm = HomeViewModel(
      repository: const FakeCatalogRepository(),
      cache: cache,
    );
    await vm.load();
    expect(await cache.read(), isNotNull);
  });

  test('a read that fails shows the kept shops, and says they are kept', () async {
    const cache = PrefsHomeCache();
    final at = DateTime.now().subtract(const Duration(hours: 2));
    await cache.write(_home(), at);

    final vm = HomeViewModel(repository: const _Offline(), cache: cache);
    await vm.load();

    expect(vm.failed, isFalse, reason: 'an offline home is not an error screen');
    expect(vm.showingStale, isTrue);
    expect(vm.staleAt, at);
    expect(vm.data!.vendors.single.name('en'), 'Abu Tarek Restaurant');
  });

  test('no kept shops: the error screen stays exactly as it was', () async {
    final vm = HomeViewModel(
      repository: const _Offline(),
      cache: const PrefsHomeCache(),
    );
    await vm.load();
    expect(vm.failed, isTrue);
    expect(vm.showingStale, isFalse);
    expect(vm.data, isNull);
  });

  test('no cache at all: no fallback, no pretending', () async {
    final vm = HomeViewModel(repository: const _Offline());
    await vm.load();
    expect(vm.failed, isTrue);
    expect(vm.showingStale, isFalse);
  });

  testWidgets('the offline home carries the banner and a way to call', (
    tester,
  ) async {
    const cache = PrefsHomeCache();
    await cache.write(
      _home(),
      DateTime.now().subtract(const Duration(hours: 2)),
    );
    final vm = HomeViewModel(repository: const _Offline(), cache: cache);
    await vm.load();
    String? dialled;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: CatalogLocalizations.localizationsDelegates,
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          body: HomeBody(
            vm: vm,
            repository: const FakeCatalogRepository(),
            onCall: (number) => dialled = number,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.textContaining('These shops are from 2 hours'),
      findsOneWidget,
    );
    expect(find.text('Abu Tarek Restaurant'), findsWidgets);
    await tester.ensureVisible(find.text('Call').first);
    await tester.tap(find.text('Call').first);
    await tester.pump();
    expect(dialled, '0100 123 4567');
  });
}
