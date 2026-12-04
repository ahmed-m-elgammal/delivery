import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Slow implements DishSearchRepository {
  final calls = <String>[];

  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) async {
    calls.add('$query|$openOnly');
    return const [];
  }
}

void main() {
  const repo = FakeDishSearchRepository();

  test('searchNorm folds Arabic letter variants and marks', () {
    expect(searchNorm('أَحمد'), searchNorm('احمد'));
    expect(searchNorm('مشوية'), searchNorm('مشويه'));
    expect(searchNorm('كشرى'), searchNorm('كشري'));
    expect(searchNorm('ABC'), 'abc');
  });

  test('finds dishes by English and Arabic name across vendors', () async {
    final en = await repo.search('shawarma');
    expect(en, isNotEmpty);
    expect(en.every((h) => h.nameEn.contains('shawarma')), isTrue);
    expect(en.map((h) => h.vendorId).toSet().length, greaterThan(1));
    final ar = await repo.search('شاورما');
    expect(ar.length, en.length);
  });

  test('tolerates Arabic letter variants', () async {
    final exact = await repo.search('فراخ مشوية');
    final variant = await repo.search('فراخ مشويه');
    expect(exact, isNotEmpty);
    expect(variant.length, exact.length);
  });

  test('a vendor name matches, and open now hides closed vendors', () async {
    final byVendor = await repo.search('nour bakery');
    expect(byVendor, isNotEmpty);
    expect(byVendor.every((h) => !h.isOpen), isTrue);
    final open = await repo.search('nour bakery', openOnly: true);
    expect(open, isEmpty);
  });

  test('open vendors are listed before closed ones', () async {
    final hits = await repo.search('shawarma');
    final firstClosed = hits.indexWhere((h) => !h.isOpen);
    if (firstClosed != -1) {
      expect(hits.skip(firstClosed).every((h) => !h.isOpen), isTrue);
    }
  });

  test('one letter or nothing finds nothing', () async {
    expect(await repo.search('s'), isEmpty);
    expect(await repo.search('  '), isEmpty);
  });

  test('the view model waits, asks once, and ignores stale answers', () async {
    final slow = _Slow();
    final vm = SearchViewModel(
      repository: slow,
      delay: const Duration(milliseconds: 20),
    );
    vm
      ..setQuery('pi')
      ..setQuery('piz')
      ..setQuery('pizza');
    expect(vm.loading, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(slow.calls, ['pizza|false']);
    expect(vm.loading, isFalse);
    vm.setOpenOnly(true);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(slow.calls.last, 'pizza|true');
    vm.setQuery('p');
    expect(vm.hasQuery, isFalse);
    expect(vm.results, isEmpty);
    vm.dispose();
  });
}
