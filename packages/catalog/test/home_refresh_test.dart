import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/home_body.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';

/// Counts home reads so a test can see a refresh actually happen.
class _CountingCatalog extends CatalogRepository {
  _CountingCatalog(this._inner);

  final CatalogRepository _inner;
  int homes = 0;
  bool fail = false;

  /// The point each read asked with: a double that accepts the point and drops
  /// it cannot tell a refresh that re-read the address from one that reused it.
  final List<(double?, double?)> points = [];

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) {
    homes++;
    points.add((nearLat, nearLon));
    if (fail) throw StateError('read failed');
    return _inner.fetchHome(nearLat: nearLat, nearLon: nearLon);
  }

  @override
  Future<VendorPageData> fetchVendor(String vendorId) =>
      _inner.fetchVendor(vendorId);
}

Widget _host(HomeViewModel vm, CatalogRepository repository) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    // HomeScreen rebuilds the body from the view model
    body: ListenableBuilder(
      listenable: vm,
      builder: (context, _) => HomeBody(vm: vm, repository: repository),
    ),
  ),
);

void main() {
  test('refresh re-reads the home and keeps it on screen', () async {
    final repository = _CountingCatalog(const FakeCatalogRepository());
    final vm = HomeViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    expect(repository.homes, 1);
    expect(await vm.refresh(), isTrue);
    expect(repository.homes, 2);
    expect(vm.data, isNotNull);
    expect(vm.failed, isFalse);
  });

  test('a failed refresh keeps what the customer sees', () async {
    final repository = _CountingCatalog(const FakeCatalogRepository());
    final vm = HomeViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    final before = vm.data;
    repository.fail = true;
    expect(await vm.refresh(), isFalse);
    expect(vm.data, same(before));
    // no error screen, no skeleton: the home stays as it was
    expect(vm.failed, isFalse);
  });

  testWidgets('pulling the home down re-reads it', (tester) async {
    final repository = _CountingCatalog(const FakeCatalogRepository());
    final vm = HomeViewModel(repository: repository);
    addTearDown(vm.dispose);
    final loading = vm.load();
    await tester.pumpWidget(_host(vm, repository));
    // the fake answers after AppDuration.medium
    await tester.pump(const Duration(seconds: 1));
    await loading;
    expect(vm.data, isNotNull);
    expect(repository.homes, 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(repository.homes, 2);
    // let the indicator retract so no timer outlives the test
    await tester.pump(const Duration(seconds: 1));
  });
}
