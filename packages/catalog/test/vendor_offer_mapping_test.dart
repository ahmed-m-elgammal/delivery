import 'package:catalog/catalog.dart';
import 'package:catalog/src/data/catalog_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0341: the card read carries the shop's live approved offer, and the mapper
/// turns it into the two languages and an end time - or into nothing at all,
/// which is what hides the deals rail.
void main() {
  Map<String, dynamic> row({Object? label, Object? endsAt}) => {
    'vendor_id': 'v1',
    'type_code': 'restaurant',
    'name': {'ar': 'مطعم', 'en': 'Shop'},
    'logo_key': null,
    'cover_key': 'brands/v1/cover.jpg',
    'delivery_mode': 'platform_riders',
    'is_busy': false,
    'is_open': true,
    'prep_time_min': 20,
    'from_fee': 1500,
    'recent_orders': 0,
    'is_new': false,
    'category_names': [
      {'ar': 'فلافل', 'en': 'Falafel'},
    ],
    'offer_label': label,
    'offer_ends_at': endsAt,
  };

  test('a live offer reaches the card in both languages', () {
    final vendor = CatalogMapper.vendor(
      row(
        label: {'ar': 'خصم 20% على المنيو', 'en': '20% off the menu'},
        endsAt: '2026-12-30T21:00:00+00:00',
      ),
    );
    expect(vendor.hasOffer, isTrue);
    expect(vendor.offer('en'), '20% off the menu');
    expect(vendor.offer('ar'), 'خصم 20% على المنيو');
    expect(vendor.offerEndsAt, DateTime.parse('2026-12-30T21:00:00+00:00'));
  });

  test('a card with no offer carries nothing', () {
    final vendor = CatalogMapper.vendor(row());
    expect(vendor.hasOffer, isFalse);
    expect(vendor.offer('en'), isNull);
    expect(vendor.offer('ar'), isNull);
    expect(vendor.offerEndsAt, isNull);
  });

  test('a label with no end time is not an offer', () {
    // the function only returns live rows, so this is a shape that should not
    // happen; if it does, the rail stays hidden rather than showing a claim
    // that nothing says when it stops
    final vendor = CatalogMapper.vendor(
      row(label: {'ar': 'خصم', 'en': 'Deal'}),
    );
    expect(vendor.hasOffer, isFalse);
  });
}
