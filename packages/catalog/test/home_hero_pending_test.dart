import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/home_hero.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The hero's reserved slot: while the orders read is open the hero keeps the
/// height a card needs, so the vendor list below it does not jump when the card
/// lands.
///
/// No preview covers this state - the preview harness resolves the orders read
/// before it captures, and a preview that drew the same thing as another would
/// look like coverage without being any. This measures it instead.
///
/// Two things that cost a run each while writing it: the fake catalog resolves
/// after AppDuration.medium, so fetching it inside the test body hangs the test
/// and it has to go through tester.runAsync; and AppSize lives in core, not in
/// material_ui or shared_ui.
void main() {
  setUpAll(loadBrandFonts);

  Future<double> heroHeight(WidgetTester tester, {required bool pending}) async {
    // the fake resolves after AppDuration.medium, so it has to run in real
    // async before the widget is pumped or the test never settles
    late HomeData data;
    await tester.runAsync(() async {
      data = await FakeCatalogRepository(
        customer: FakeCustomer.newcomer,
      ).fetchHome();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(
          body: HomeHero(data: data, pending: pending),
        ),
      ),
    );
    await tester.pump();
    return tester.getSize(find.byType(HomeHero)).height;
  }

  testWidgets('the reserved hero is already the height the card will need', (
    tester,
  ) async {
    final reserved = await heroHeight(tester, pending: true);
    final settled = await heroHeight(tester, pending: false);
    expect(reserved, greaterThanOrEqualTo(AppSize.promoCard));
    // the same height with the read open and with it settled is what "the list
    // does not move" means; if the reservation stopped working these diverge
    expect(reserved, settled);
  });
}
