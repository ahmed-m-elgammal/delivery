import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/data/offer_mapper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_harness/test_harness.dart';

class _Failing implements OfferRepository {
  @override
  Future<Offer?> newestLive() async => throw StateError('offline');
}

class _Sequence implements OfferRepository {
  _Sequence(this._offers);
  final List<Offer?> _offers;

  @override
  Future<Offer?> newestLive() async => _offers.removeAt(0);
}

Offer _offer(String id) =>
    Offer(id: id, titleEn: 'T $id', titleAr: 'ع $id', bodyEn: 'B', bodyAr: 'ن');

void main() {
  group('OfferPopupViewModel', () {
    test('shows an offer once', () async {
      final vm = OfferPopupViewModel(const FakeOfferRepository.sample());
      expect(await vm.takeNext(), isNotNull);
      expect(await vm.takeNext(), isNull);
    });

    test('a newer offer shows even after an older one was closed', () async {
      final vm = OfferPopupViewModel(
        _Sequence([_offer('a'), _offer('a'), _offer('b')]),
      );
      expect((await vm.takeNext())?.id, 'a');
      expect(await vm.takeNext(), isNull);
      expect((await vm.takeNext())?.id, 'b');
    });

    test('an offer closed in an earlier launch stays closed', () async {
      final seen = InMemorySeenOffers();
      final first = OfferPopupViewModel(_Sequence([_offer('a')]), seen: seen);
      expect((await first.takeNext())?.id, 'a');
      final afterRestart = OfferPopupViewModel(
        _Sequence([_offer('a'), _offer('b')]),
        seen: seen,
      );
      expect(await afterRestart.takeNext(), isNull);
      expect((await afterRestart.takeNext())?.id, 'b');
    });

    test('the device store remembers across instances', () async {
      SharedPreferences.setMockInitialValues({});
      await PrefsSeenOffers().markSeen('a');
      expect(await PrefsSeenOffers().hasSeen('a'), isTrue);
      expect(await PrefsSeenOffers().hasSeen('b'), isFalse);
    });

    test('no live offer shows nothing', () async {
      expect(
        await OfferPopupViewModel(const FakeOfferRepository()).takeNext(),
        isNull,
      );
    });

    test('a failed read shows nothing and does not throw', () async {
      expect(await OfferPopupViewModel(_Failing()).takeNext(), isNull);
    });
  });

  group('offerFromRow', () {
    final row = <String, dynamic>{
      'id': 'x',
      'title': {'ar': 'ع', 'en': 'E'},
      'body': {'ar': 'ن', 'en': 'N'},
      'promo_code': 'WELCOME10',
    };

    test('reads both languages and the code', () {
      final offer = offerFromRow(row)!;
      expect(offer.title('ar'), 'ع');
      expect(offer.body('en'), 'N');
      expect(offer.promoCode, 'WELCOME10');
    });

    test('a missing or empty code is no code', () {
      expect(offerFromRow({...row, 'promo_code': null})!.promoCode, isNull);
      expect(offerFromRow({...row, 'promo_code': ''})!.promoCode, isNull);
    });

    test('a row missing a language is skipped', () {
      expect(
        offerFromRow({
          ...row,
          'title': {'en': 'E'},
        }),
        isNull,
      );
    });
  });

  group('home popup', () {
    Future<void> pumpHome(
      WidgetTester tester,
      OfferPopupViewModel vm,
      List<String> applied,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: HomeScreen(
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            onApplyPromoCode: applied.add,
            offerPopup: vm,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    testWidgets('shows over home and Use code hands the code on', (
      tester,
    ) async {
      final applied = <String>[];
      await pumpHome(
        tester,
        OfferPopupViewModel(const FakeOfferRepository.sample()),
        applied,
      );
      expect(find.text('New offer: 10% off'), findsOneWidget);
      await tester.tap(find.text('Use code'));
      await tester.pumpAndSettle();
      expect(applied, ['WELCOME10']);
      expect(find.text('New offer: 10% off'), findsNothing);
    });

    testWidgets('Close dismisses it', (tester) async {
      await pumpHome(
        tester,
        OfferPopupViewModel(const FakeOfferRepository.sample()),
        [],
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('New offer: 10% off'), findsNothing);
    });

    testWidgets('no offer, no popup', (tester) async {
      await pumpHome(
        tester,
        OfferPopupViewModel(const FakeOfferRepository()),
        [],
      );
      expect(find.byType(OfferPopup), findsNothing);
    });
  });
}
