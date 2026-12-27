import 'package:cart/src/presentation/widgets/checkout_help_row.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'cart_test_pump.dart';

/// The help row under the order: the shop's own number, from the branch the
/// order is cooked at, because that is the only number that can change what is
/// in the bag. Each button appears only when it can actually reach someone.
void main() {
  // tall enough that the row is laid out without scrolling
  const phone = Size(1170, 6000);

  testWidgets('the help row calls the shop that is cooking the order', (
    t,
  ) async {
    final opened = <Uri>[];
    await pumpCart(
      t,
      const Locale('en'),
      empty: false,
      size: phone,
      onOpenLink: opened.add,
    );

    expect(find.text('Need help?'), findsOneWidget);
    await t.tap(find.text('Call the shop'));
    expect(opened.single.toString(), 'tel:+20223456789');
    // the fixture branch has a landline, which WhatsApp cannot reach, so that
    // button is not drawn at all
    expect(find.text('WhatsApp the shop'), findsNothing);
  });

  testWidgets('a build with no launcher draws no help row', (t) async {
    await pumpCart(t, const Locale('en'), empty: false, size: phone);

    expect(find.text('Need help?'), findsNothing);
    expect(find.text('Call the shop'), findsNothing);
  });

  group('vendorHelpActions', () {
    test('a shop with no phone draws nothing', () {
      final actions = vendorHelpActions(
        parts: [_part(_vendor('v1', const []))],
        open: (_) {},
        message: 'hi',
      );

      expect(actions.call, isNull);
      expect(actions.whatsApp, isNull);
    });

    test('a cart from two shops has no single number to call', () {
      final actions = vendorHelpActions(
        parts: [
          _part(_vendor('v1', const ['+201025846123'])),
          _part(_vendor('v2', const ['+201025846123'])),
        ],
        open: (_) {},
        message: 'hi',
      );

      expect(actions.call, isNull);
      expect(actions.whatsApp, isNull);
    });

    test('a home kitchen has no number to call', () {
      // her phones are hers (0343): the row would dial the kitchen
      final actions = vendorHelpActions(
        parts: [
          _part(_homeKitchen),
        ],
        open: (_) {},
        message: 'hi',
      );

      expect(actions.call, isNull);
      expect(actions.whatsApp, isNull);
    });

    test('a mobile gets Call and WhatsApp', () {
      final opened = <Uri>[];
      final actions = vendorHelpActions(
        parts: [
          _part(_vendor('v1', const ['0102 584 6123'])),
        ],
        open: opened.add,
        message: 'hi',
      );

      actions.call!();
      actions.whatsApp!();
      expect(opened.first.toString(), 'tel:+201025846123');
      expect(opened.last.host, 'wa.me');
      expect(opened.last.path, '/201025846123');
    });
  });
}

CartVendorPart _part(Vendor vendor) =>
    CartVendorPart(vendor: vendor, lines: const []);

/// A home kitchen with her own number on the branch: the help row must not
/// dial it (0343).
const _homeKitchen = Vendor(
  id: 'mom',
  nameEn: 'Umm Ahmed',
  nameAr: 'أم أحمد',
  typeEn: 'Home Food',
  typeAr: 'الأكل البيتي',
  typeCode: 'home_kitchen',
  etaMinMinutes: 35,
  etaMaxMinutes: 35,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: [],
  categoriesAr: [],
  fleet: DeliveryFleet.marketak,
  branchName: 'home',
  branchAddress: 'Her street 4, Flat 12',
  branchPhones: ['01034300001'],
);

Vendor _vendor(String id, List<String> phones) => Vendor(
  id: id,
  nameEn: 'Demo Kitchen',
  nameAr: 'ديمو كيتشن',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: const ['Grills'],
  categoriesAr: const ['مشويات'],
  fleet: DeliveryFleet.marketak,
  branchPhones: phones,
);
