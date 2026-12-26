import 'dart:ui' show Tristate;

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/vendor_kind_cards.dart';
import 'package:catalog/src/presentation/widgets/home_header.dart';
import 'package:catalog/src/presentation/widgets/menu_item_row.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// The catalog controls that carried a name but no button role.
///
/// The menu row, the open item's photo block and the home's category tile are
/// all things a customer taps, and each already told a reader what it was. What
/// they did not say is that they can be pressed. The tile is the interesting
/// one: it was wrapped in `Semantics(button: true)` already, but it wraps an
/// [AppCard], and a Card opens its own semantics node, so the flag landed on an
/// empty node beside the words. That is why these assertions read the node the
/// words live in rather than trusting the wrapper.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );
    await tester.pump();
  }

  bool flag(Object? value) =>
      value is bool ? value : value == Tristate.isTrue;

  bool isButton(WidgetTester tester, Finder finder) {
    final node = tester.getSemantics(finder).getSemanticsData();
    return flag(node.flagsCollection.isButton);
  }

  testWidgets('a menu row is a button and keeps its dish name', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      MenuItemRow(
        product: FakeCatalogRepository.fixtureProduct('chicken-shawarma'),
        onAdd: () {},
        onTap: () {},
      ),
    );
    final name = find.textContaining('Chicken shawarma');
    expect(name, findsWidgets);
    expect(isButton(tester, name.first), isTrue);
    expect(
      tester
          .getSemantics(name.first)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('a kind card is a button and keeps its label', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      VendorKindCards(
        kinds: const [
          VendorKind(
            code: 'restaurant',
            codes: ['restaurant'],
            nameEn: 'Restaurant',
            nameAr: 'مطعم',
          ),
          VendorKind(
            code: 'market',
            codes: ['market'],
            nameEn: 'Market',
            nameAr: 'ماركت',
          ),
        ],
        selected: const VendorKind(
          code: 'restaurant',
          codes: ['restaurant'],
          nameEn: 'Restaurant',
          nameAr: 'مطعم',
        ),
        onTap: (_) {},
      ),
    );
    final label = find.textContaining('Restaurants');
    expect(label, findsWidgets);
    expect(isButton(tester, label.first), isTrue);
    // the whole point of moving the state inside the card: a reader hears
    // which category is showing on the same node as the role
    expect(
      flag(
        tester
            .getSemantics(label.first)
            .getSemanticsData()
            .flagsCollection
            .isSelected,
      ),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('the home address block is a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      HomeHeader(
        address: 'El Salam St, building 12',
        cartItemCount: 2,
        onCartTap: () {},
        onAddressTap: () {},
      ),
    );
    expect(isButton(tester, find.text('El Salam St, building 12')), isTrue);
    handle.dispose();
  });

  testWidgets('the header cart is a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      HomeHeader(
        address: 'El Salam St, building 12',
        cartItemCount: 2,
        onCartTap: () {},
        onAddressTap: () {},
      ),
    );
    expect(isButton(tester, find.text('2')), isTrue);
    handle.dispose();
  });

  testWidgets('the open item closes from a button, and its choices are buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: VendorScreen(
            vendorId: 'abu-tarek',
            repository: const _MenuWithOptions(),
            cartRepository: InMemoryCartRepository(),
            pricing: const PreviewPricing(),
            onCall: (_) {},
            onWhatsApp: (_) {},
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.tap(find.text(previewShawarma.name('en')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    // the item opened in place: its own block is the way back, and every choice
    // under it is a control too
    expect(
      isButton(tester, find.textContaining('Chicken shawarma - Large').first),
      isTrue,
    );
    expect(isButton(tester, find.textContaining('Baladi bread').first), isTrue);
    expect(
      isButton(tester, find.textContaining('Extra cheese').first),
      isTrue,
    );
    handle.dispose();
  });
}

/// The fixture menu with one item sold with choices at the top.
class _MenuWithOptions extends CatalogRepository {
  const _MenuWithOptions();

  @override
  Future<VendorPageData> fetchVendor(String vendorId) async {
    final base = await const FakeCatalogRepository().fetchVendor(vendorId);
    return VendorPageData(
      vendor: base.vendor,
      addressEn: base.addressEn,
      addressAr: base.addressAr,
      phones: base.phones,
      sections: base.sections,
      products: [previewShawarma, ...base.products],
    );
  }

  @override
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) => throw UnimplementedError();
}
