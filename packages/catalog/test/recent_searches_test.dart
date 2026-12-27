import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Idea 10 (26 Dec 2026): the last four words the customer searched, kept on
/// this phone alone, one tap to run again, and a Clear that forgets them. The
/// list is written when a search actually runs, not on every keystroke, and a
/// word typed a letter at a time is one entry.

/// A search that answers instantly with nothing, so the view model's own
/// bookkeeping is what the test reads.
class _Silent implements DishSearchRepository {
  final calls = <String>[];

  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) async {
    calls.add(query);
    return const [];
  }
}

Widget _searchHost(SearchViewModel vm) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: SearchScreen(
    repository: const FakeDishSearchRepository(),
    onOpenVendor: (_) {},
    viewModel: vm,
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the newest four words are kept, newest first', () async {
    const store = PrefsRecentSearches();
    for (final word in ['shawarma', 'crepe', 'bakery', 'koshary', 'falafel']) {
      await store.record(word);
    }
    expect(await store.load(), ['falafel', 'koshary', 'bakery', 'crepe']);
  });

  test('a searched word is kept even when a later one starts with it', () async {
    // a search runs when the customer pauses, so a word that was actually
    // searched is a search of its own: "shaw" and "shawarma" are two chips
    const store = PrefsRecentSearches();
    await store.record('shaw');
    await store.record('shawarma');
    expect(await store.load(), ['shawarma', 'shaw']);
  });

  test('two different words that start alike are both kept', () async {
    const store = PrefsRecentSearches();
    await store.record('pizza');
    await store.record('pizzeria');
    expect(await store.load(), ['pizzeria', 'pizza']);
  });

  test('two different words that start alike stay separate in either order', () async {
    const store = PrefsRecentSearches();
    await store.record('pizzeria');
    await store.record('pizza');
    expect(await store.load(), ['pizza', 'pizzeria']);
  });

  test('a longer search that continues the older one folds into it', () async {
    const store = PrefsRecentSearches();
    await store.record('shawarma');
    await store.record('shawarma sandwich');
    expect(await store.load(), ['shawarma sandwich']);
    await store.record('crepe');
    await store.record('crepe-extra');
    expect(await store.load(), ['crepe-extra', 'shawarma sandwich']);
  });

  test('the same word again moves to the front without doubling', () async {
    const store = PrefsRecentSearches();
    await store.record('crepe');
    await store.record('bakery');
    await store.record('Crepe');
    expect(await store.load(), ['Crepe', 'bakery']);
  });

  test('an empty query is not a word', () async {
    const store = PrefsRecentSearches();
    await store.record('   ');
    expect(await store.load(), isEmpty);
  });

  test('Clear forgets everything', () async {
    const store = PrefsRecentSearches();
    await store.record('crepe');
    expect(await store.clear(), isEmpty);
    expect(await store.load(), isEmpty);
  });

  test('a search that runs is the one that is kept', () async {
    final search = _Silent();
    final vm = SearchViewModel(
      repository: search,
      delay: Duration.zero,
      recent: const PrefsRecentSearches(),
    );
    await vm.loadRecent();
    vm.setQuery('shawarma');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(search.calls, ['shawarma']);
    expect(vm.recentSearches, ['shawarma']);
  });

  test('a tap on a kept word runs it again', () async {
    final search = _Silent();
    final vm = SearchViewModel(
      repository: search,
      delay: Duration.zero,
      recent: const PrefsRecentSearches(),
    );
    await vm.loadRecent();
    vm.useRecent('crepe');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(vm.query, 'crepe');
    expect(search.calls, ['crepe']);
  });

  test('no store, no block: the view model keeps nothing', () async {
    final vm = SearchViewModel(
      repository: _Silent(),
      delay: Duration.zero,
    );
    await vm.loadRecent();
    vm.setQuery('shawarma');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(vm.recentSearches, isEmpty);
  });

  testWidgets('English: the block sits above the categories, with Clear', (
    tester,
  ) async {
    await const PrefsRecentSearches().record('crepe');
    await const PrefsRecentSearches().record('bakery');
    final search = _Silent();
    final vm = SearchViewModel(
      repository: search,
      delay: Duration.zero,
      recent: const PrefsRecentSearches(),
    );
    await vm.loadRecent();
    await tester.pumpWidget(_searchHost(vm));
    await tester.pump();

    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    expect(find.text('bakery'), findsOneWidget);
    expect(find.text('crepe'), findsOneWidget);

    // one tap runs the word again
    await tester.tap(find.text('crepe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(search.calls, ['crepe']);
    // and the block steps aside while the field holds a word
    expect(find.text('Recent'), findsNothing);
  });

  testWidgets('Clear removes the block', (tester) async {
    await const PrefsRecentSearches().record('crepe');
    final vm = SearchViewModel(
      repository: _Silent(),
      delay: Duration.zero,
      recent: const PrefsRecentSearches(),
    );
    await vm.loadRecent();
    await tester.pumpWidget(_searchHost(vm));
    await tester.pump();
    expect(find.text('Recent'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Recent'), findsNothing);
    expect(await const PrefsRecentSearches().load(), isEmpty);
  });

  testWidgets('Arabic, right to left: the same block in Arabic', (
    tester,
  ) async {
    await const PrefsRecentSearches().record('شاورما');
    final vm = SearchViewModel(
      repository: _Silent(),
      delay: Duration.zero,
      recent: const PrefsRecentSearches(),
    );
    await vm.loadRecent();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: SearchScreen(
          repository: const FakeDishSearchRepository(),
          onOpenVendor: (_) {},
          viewModel: vm,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('آخر بحث'), findsOneWidget);
    expect(find.text('امسح'), findsOneWidget);
    expect(find.text('شاورما'), findsOneWidget);
  });
}
