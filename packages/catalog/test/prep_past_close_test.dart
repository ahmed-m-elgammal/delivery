import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// The kitchen's own two numbers, compared: how long it needs to cook this
/// order, and how long it has before the shutters come down.
///
/// Ali's rule (29 Dec 2026) is to say it plainly and let the customer order, so
/// this comparison refuses nothing. It decides only whether the line is drawn,
/// and it never draws one with a blank where a number belongs.
Vendor _vendor({
  int prep = 25,
  DateTime? closesAt,
  VendorStatus status = VendorStatus.open,
}) => Vendor(
  id: 'abu-tarek',
  nameEn: 'Abu Tarek Restaurant',
  nameAr: 'مطعم أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: prep,
  etaMaxMinutes: prep,
  deliveryFeePiasters: 1500,
  status: status,
  hoursLineEn: 'Open 9:00 AM - 11:00 PM',
  hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
  categoriesEn: const ['Falafel'],
  categoriesAr: const ['فلافل'],
  fleet: DeliveryFleet.marketak,
  closesAt: closesAt,
);

void main() {
  final closing = DateTime(2026, 12, 26, 23, 0);
  final at = DateTime(2026, 12, 26, 22, 40);

  test('prep that runs past the closing time is named with both numbers', () {
    final late = PrepPastClose.of(_vendor(closesAt: closing), at);

    expect(late, isNotNull);
    expect(late!.prepMinutes, 25);
    expect(late.minutesLeft, 20);
  });

  test('prep that finishes before the closing time says nothing', () {
    expect(PrepPastClose.of(_vendor(prep: 15, closesAt: closing), at), isNull);
  });

  test('prep that ends exactly at the closing time says nothing', () {
    expect(PrepPastClose.of(_vendor(prep: 20, closesAt: closing), at), isNull);
  });

  test('a shop that is already closed says nothing: its own refusal stands', () {
    expect(
      PrepPastClose.of(
        _vendor(closesAt: closing, status: VendorStatus.closed),
        at,
      ),
      isNull,
    );
  });

  test('a shop with no closing time says nothing', () {
    expect(PrepPastClose.of(_vendor(), at), isNull);
  });

  test('a shop with no prep time says nothing rather than a blank', () {
    expect(PrepPastClose.of(_vendor(prep: 0, closesAt: closing), at), isNull);
  });

  test('a clock already past the closing time says nothing, not "in 0"', () {
    expect(
      PrepPastClose.of(
        _vendor(closesAt: closing),
        DateTime(2026, 12, 26, 23, 30),
      ),
      isNull,
    );
  });

  test("the numbers are the shop's own, not rounded", () {
    final late = PrepPastClose.of(
      _vendor(prep: 30, closesAt: DateTime(2026, 12, 26, 23, 7)),
      at,
    );

    expect(late?.prepMinutes, 30);
    expect(late?.minutesLeft, 27);
  });
}
