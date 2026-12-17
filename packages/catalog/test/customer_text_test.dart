import 'package:catalog/src/domain/customer_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// The note our own seed rows carry inside a customer field never reaches a
/// screen: it is taken out where stored data becomes copy.
void main() {
  test('the seed note comes out of the address', () {
    expect(
      customerText('Heliopolis, Cairo (seed location, not a verified storefront)'),
      'Heliopolis, Cairo',
    );
    expect(
      customerText('Maadi, Cairo (SEED LOCATION, NOT A VERIFIED STOREFRONT)'),
      'Maadi, Cairo',
    );
  });

  test('the Arabic side loses the same Latin note', () {
    expect(
      customerText('مصر الجديدة، القاهرة (seed location, not a verified storefront)'),
      'مصر الجديدة، القاهرة',
    );
  });

  test('a note typed without brackets takes the rest of the line with it', () {
    expect(customerText('Nasr City, Cairo - seed location'), 'Nasr City, Cairo');
    expect(customerText('Nasr City, Cairo, todo: confirm'), 'Nasr City, Cairo');
  });

  test('an address a vendor typed is left exactly as it was', () {
    expect(customerText('El Salam St, Al Arish'), 'El Salam St, Al Arish');
    expect(customerText('شارع السلام، العريش'), 'شارع السلام، العريش');
    expect(customerText('  El Salam St  '), 'El Salam St');
  });

  test('a marker inside a longer word is that vendor\'s address, not our note', () {
    expect(customerText('12 Todopaseo Street'), '12 Todopaseo Street');
    expect(customerText('Debugging Lane 4'), 'Debugging Lane 4');
    expect(customerText('شارع تودو'), 'شارع تودو');
  });

  test('a bracketed name that only contains a marker inside a word is kept', () {
    expect(customerText('شارع 9 (Todopaseo)'), 'شارع 9 (Todopaseo)');
    expect(customerText('9 Debugging Lane (shop 4)'), '9 Debugging Lane (shop 4)');
  });

  test('a bracketed note is dropped, and the address with it kept', () {
    expect(
      customerText('Heliopolis, Cairo (placeholder)'),
      'Heliopolis, Cairo',
    );
  });

  test('a value that was nothing but a note comes back empty', () {
    expect(customerText('(placeholder)'), '');
    expect(customerText('debug'), '');
    expect(customerText(''), '');
  });
}
