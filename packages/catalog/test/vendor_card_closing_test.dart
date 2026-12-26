import 'package:catalog/catalog.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:catalog/src/presentation/widgets/vendor_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Idea 3, the display half: an open shop whose shutters are close says how long
/// is left. The threshold is the server's (`closing_soon_minutes`, 0341), the
/// closing time is the server's (`closes_local`), and the minutes are a clock
/// difference the card prints, never a number it invents.

Vendor _vendor({
  VendorStatus status = VendorStatus.open,
  DateTime? closesAt,
  bool closesSoon = false,
}) => Vendor(
  id: 'abu-tarek',
  nameEn: 'Abu Tarek Restaurant',
  nameAr: 'مطعم أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 25,
  etaMaxMinutes: 35,
  deliveryFeePiasters: 1500,
  status: status,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
  categoriesEn: const ['Falafel'],
  categoriesAr: const ['فلافل'],
  fleet: DeliveryFleet.marketak,
  closesAt: closesAt,
  closesSoon: closesSoon,
);

Future<void> _pump(
  WidgetTester tester,
  Vendor vendor, {
  Locale locale = const Locale('en'),
  DateTime? now,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(body: VendorCard(vendor: vendor, now: now)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadBrandFonts);

  final closing = DateTime(2026, 12, 26, 23, 0);

  group('minutes until close', () {
    test('is the clock difference, in whole minutes', () {
      expect(
        _vendor(closesAt: closing).minutesUntilClose(
          DateTime(2026, 12, 26, 22, 40),
        ),
        20,
      );
    });

    test('is null when the shop has no closing time', () {
      expect(_vendor().minutesUntilClose(DateTime(2026, 12, 26, 22, 40)), isNull);
    });

    test('never counts backwards past the closing time', () {
      expect(
        _vendor(closesAt: closing).minutesUntilClose(
          DateTime(2026, 12, 26, 23, 30),
        ),
        0,
      );
    });
  });

  group('the read', () {
    Map<String, dynamic> row({Object? closes, Object? soon, bool open = true}) => {
      'vendor_id': 'abu-tarek',
      'name': {'en': 'Abu Tarek', 'ar': 'أبو طارق'},
      'is_open': open,
      'is_busy': false,
      'prep_time_min': 25,
      'from_fee': 1500,
      'next_open_local': open ? null : '2026-12-27T07:00:00',
      'closes_local': closes,
      'closing_soon': soon,
    };

    test('an open shop carries the closing time the server sent', () {
      final vendor = CatalogMapper.vendor(
        row(closes: '2026-12-26T23:00:00', soon: true),
      );
      expect(vendor.closesAt, DateTime(2026, 12, 26, 23));
      expect(vendor.closesSoon, isTrue);
    });

    test('a closed shop carries no closing time, whatever the row says', () {
      final vendor = CatalogMapper.vendor(
        row(open: false, closes: '2026-12-26T23:00:00', soon: true),
      );
      expect(vendor.closesAt, isNull);
      expect(vendor.closesSoon, isFalse);
      expect(vendor.opensAt, DateTime(2026, 12, 27, 7));
    });

    test('a read from before 0341 answers nothing rather than throwing', () {
      final vendor = CatalogMapper.vendor(row());
      expect(vendor.closesAt, isNull);
      expect(vendor.closesSoon, isFalse);
    });
  });

  testWidgets('a shop closing soon says how long is left', (t) async {
    await _pump(
      t,
      _vendor(closesAt: closing, closesSoon: true),
      now: DateTime(2026, 12, 26, 22, 40),
    );

    expect(find.text('20 min left'), findsOneWidget);
  });

  testWidgets('a shop that is not closing soon says nothing about closing', (t) async {
    await _pump(
      t,
      _vendor(closesAt: closing),
      now: DateTime(2026, 12, 26, 22, 40),
    );

    // the server decides what "soon" is; the card does not have a threshold
    expect(find.text('20 min left'), findsNothing);
  });

  testWidgets('Arabic says it in Arabic', (t) async {
    await _pump(
      t,
      _vendor(closesAt: closing, closesSoon: true),
      locale: const Locale('ar'),
      now: DateTime(2026, 12, 26, 22, 40),
    );

    expect(find.text('فاضل 20 دقيقة'), findsOneWidget);
  });

  testWidgets('a closed shop still says when it opens, not how long is left', (
    t,
  ) async {
    await _pump(
      t,
      _vendor(status: VendorStatus.closed, closesAt: closing),
      now: DateTime(2026, 12, 26, 22, 40),
    );

    expect(find.text('20 min left'), findsNothing);
  });
}
