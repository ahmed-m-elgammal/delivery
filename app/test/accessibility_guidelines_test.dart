import 'dart:ui' show Tristate;

import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/dish_hit_tile.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal/legal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// The accessibility gates, run against the real screens in both languages.
///
/// The preview tests next door prove what each screen looks like. These prove
/// what a screen reader and a thumb get from it, so the three fixes that made
/// them usable (a named control, a 48dp target, a message that says itself) do
/// not come back as regressions the next time a row is redrawn. Every
/// assertion runs on the widget a customer reaches, never on a copy of it, and
/// nothing is excluded from a guideline to make it pass.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(
    WidgetTester tester,
    Locale locale,
    Widget home, {
    Size size = const Size(390, 900),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: home,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// The semantics node a widget lands in.
  SemanticsNode nodeOf(WidgetTester tester, Finder finder) =>
      tester.getSemantics(finder);

  bool flag(
    WidgetTester tester,
    Finder finder,
    Object? Function(SemanticsFlags) f,
  ) {
    final value = f(nodeOf(tester, finder).getSemanticsData().flagsCollection);
    return value is bool ? value : value == Tristate.isTrue;
  }

  group('order tracking', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final lang = locale.languageCode;
      testWidgets('every control is reachable and named $lang', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          locale,
          OrderTrackingScreen(repository: _TrackingRepository()),
          size: const Size(390, 1400),
        );
        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
        );
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
        );
        handle.dispose();
      });

      testWidgets('the step headline is a live region $lang', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          locale,
          OrderTrackingScreen(repository: _TrackingRepository()),
          size: const Size(390, 1400),
        );
        // one live region on the screen: the headline. A second one would mean
        // the step is announced twice on every change.
        final live = find.byWidgetPredicate(
          (widget) => widget is Semantics && (widget.properties.liveRegion ?? false),
        );
        expect(live, findsOneWidget);
        final headline = find.descendant(of: live, matching: find.byType(Text));
        expect(headline, findsOneWidget);
        expect(flag(tester, headline, (f) => f.isLiveRegion), isTrue);
        handle.dispose();
      });

      testWidgets('the vendor tabs say which one is showing $lang', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          locale,
          OrderTrackingScreen(repository: _TrackingRepository()),
          size: const Size(390, 1400),
        );
        // the name is on the part card and again on its tab, the tab last
        final tabs = find.text(_vendorName(locale));
        expect(tabs, findsNWidgets(2));
        expect(flag(tester, tabs.last, (f) => f.isSelected), isTrue);
        expect(flag(tester, tabs.last, (f) => f.isButton), isTrue);
        // the target the guideline measures is the node's box, not the glyph
        expect(
          nodeOf(tester, tabs.last).rect.height,
          greaterThanOrEqualTo(AppSize.tapTarget),
        );
        handle.dispose();
      });
    }
  });

  group('search results', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final lang = locale.languageCode;
      testWidgets('a closed vendor keeps its name and price readable $lang', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final catalog = FakeCatalogRepository();
        final vendors = (await tester.runAsync(catalog.fetchHome))!.vendors;
        final model = SearchViewModel(
          repository: const FakeDishSearchRepository(),
          vendors: vendors,
        );
        addTearDown(model.dispose);
        final cart = InMemoryCartRepository();
        await pump(
          tester,
          locale,
          SearchScreen(
            repository: model.repository,
            viewModel: model,
            cart: cart.cart,
            onViewCart: () {},
            onOpenVendor: (_) {},
          ),
          size: const Size(390, 1400),
        );
        await tester.enterText(
          find.byType(TextField),
          lang == 'ar' ? 'فراخ' : 'chicken',
        );
        tester.testTextInput.hide();
        for (var i = 0; i < vendors.length + 4; i++) {
          await tester.pump(AppDuration.medium);
        }
        await tester.pump(const Duration(milliseconds: 500));
        // the closed shop's dish: the photo is dimmed, the words beside it are
        // not.
        //
        // Not measured with textContrastGuideline: it reads the text style's
        // colour and the nearest background from the render tree, and an
        // Opacity ancestor changes neither because it composites at paint time.
        // On a59ec0e, where the whole closed card sat under one Opacity, that
        // guideline passed while the dish names and prices were painted at
        // 3.46:1, so it would have stayed green through the very regression it
        // was written for. This is what fails there instead: no word on the
        // screen is painted down, and the closed shop still dims its photo.
        final dimmed = <String>[];
        for (final text in find.byType(Text).evaluate()) {
          final words = (text.widget as Text).data;
          if (words == null || words.trim().isEmpty) continue;
          if (find
              .ancestor(
                of: find.byWidget(text.widget),
                matching: find.byType(Opacity),
              )
              .evaluate()
              .isNotEmpty) {
            dimmed.add(words);
          }
        }
        expect(
          dimmed,
          isEmpty,
          reason: 'these words are painted down with the closed card: $dimmed',
        );
        // and the dim it should have kept, at the value it should have, on a
        // closed shop's photo: "an Opacity exists" would pass on every tile
        // whether or not anything was dimmed, so this reads the value.
        final tiles = find.byType(DishHitTile);
        var closed = 0;
        for (var i = 0; i < tiles.evaluate().length; i++) {
          // a closed vendor's tile carries no onTap: it cannot be ordered from
          if (tester.widget<DishHitTile>(tiles.at(i)).onTap != null) continue;
          closed++;
          final dims = tester.widgetList<Opacity>(
            find.descendant(of: tiles.at(i), matching: find.byType(Opacity)),
          );
          expect(
            dims.map((slot) => slot.opacity).toSet(),
            {AppOpacity.dimmed},
            reason: 'the closed shop dims its photo, to the dim value',
          );
        }
        expect(closed, greaterThan(0), reason: 'the fixture has a closed vendor');
        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
        );
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
        );
        handle.dispose();
      });
    }
  });

  group('legal document', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final lang = locale.languageCode;
      testWidgets('the language chips and the refresh control $lang', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          locale,
          LegalScreen(
            document: LegalDocument.privacy,
            retryLabel: lang == 'ar' ? 'حاول مرة أخرى' : 'Try again',
            source: const _FakeSource(),
          ),
        );
        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
        );
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
        );
        // the chips are ChoiceChips, so Material names the state; this is the
        // assertion that keeps it true if the widget is ever painted by hand
        // the document opens in the app's language, so that chip is the chosen
        // one and the other is the choice
        final selected = find.text(LegalLanguage.fromCode(lang).nativeLabel);
        expect(flag(tester, selected, (f) => f.isSelected), isTrue);
        handle.dispose();
      });
    }
  });
}

/// The tracking screen reads the active order from its seam; this hands it one
/// order with two vendors, which is the state that draws the vendor tabs.
class _TrackingRepository extends InMemoryOrdersRepository {
  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async =>
      wireframeTracking();
}

class _FakeSource implements LegalSource {
  const _FakeSource();

  @override
  Future<String> load(LegalDocument document, LegalLanguage language) async =>
      '# ${document.assetStem}\n\nOne paragraph of terms.\n';
}

String _vendorName(Locale locale) =>
    locale.languageCode == 'ar' ? 'مطعم أبو طارق' : 'Abu Tarek Restaurant';
