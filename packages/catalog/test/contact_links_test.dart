import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a local number loses the trunk 0 and takes Egypt\'s 20', () {
    expect(egyptE164('0100 123 4567'), '201001234567');
    expect(egyptE164('01001234567'), '201001234567');
    expect(egyptE164('068 333 4444'), '20683334444');
  });

  test('a number that already carries the country code is left alone', () {
    expect(egyptE164('+20 100 123 4567'), '201001234567');
    expect(egyptE164('00201001234567'), '201001234567');
    expect(egyptE164('201001234567'), '201001234567');
  });

  test('no digits is no link at all', () {
    expect(egyptE164(''), isNull);
    expect(egyptE164(null), isNull);
    expect(egyptE164('call the shop'), isNull);
    expect(telUri(''), isNull);
    expect(whatsAppUri('  '), isNull);
  });

  test('the dialer and WhatsApp links carry the international number', () {
    expect(telUri('01001234567'), 'tel:+201001234567');
    expect(whatsAppUri('01001234567'), 'https://wa.me/201001234567');
  });

  test('a foreign number is not dressed up as an Egyptian one', () {
    // a UAE mobile: +971 50 123 4567 is not +20 971..., and a link built
    // from it would ring a stranger
    expect(egyptE164('+971 50 123 4567'), isNull);
    expect(egyptE164('971501234567'), isNull);
    expect(telUri('+971 50 123 4567'), isNull);
    expect(whatsAppUri('+971 50 123 4567'), isNull);
  });

  test('a number that starts with 20 but is too short is refused', () {
    // 20 plus a national number is at least 11 digits; anything shorter has
    // lost digits and dialling it reaches nobody
    expect(egyptE164('2010012345'), isNull);
    expect(whatsAppUri('2010012345'), isNull);
  });

  test('a national number one digit short is refused', () {
    // 0100123456 is a mobile with a digit missing: 20 100123456 is 11 digits
    // and rings a stranger, so the trunk-0 branch must not accept it
    expect(egyptE164('0100123456'), isNull);
    expect(whatsAppUri('0100123456'), isNull);
  });

  test('Arabic-Indic digits read as the number they are', () {
    // a vendor types the number on an Arabic keyboard
    expect(egyptE164('٠١٠٠١٢٣٤٥٦٧'), '201001234567');
    expect(egyptE164('۰۱۰۰۱۲۳۴۵۶۷'), '201001234567');
    expect(whatsAppUri('٠١٠٠ ١٢٣ ٤٥٦٧'), 'https://wa.me/201001234567');
  });

  test('a local number too short to dial is refused', () {
    expect(egyptE164('0100'), isNull);
    expect(telUri('0100'), isNull);
  });

  test('a mobile typed without the trunk 0 keeps its number', () {
    expect(egyptE164('1001234567'), '201001234567');
  });

  test('an international mobile one digit short is refused', () {
    // 20 plus nine digits is not a mobile; dialling it rings a stranger
    expect(egyptE164('20100123456'), isNull);
    expect(whatsAppUri('20100123456'), isNull);
  });

  test('a 13-digit number is not an Egyptian number', () {
    expect(egyptE164('2010012345678'), isNull);
  });

  test('an Alexandria landline works, 03 plus seven digits', () {
    // 03 123 4567 is eight national digits, not nine
    expect(egyptE164('03 123 4567'), '2031234567');
    expect(egyptE164('+20 3 123 4567'), '2031234567');
  });

  test('a landline that cannot exist is refused', () {
    // no Egyptian landline has ten national digits: 02 plus eight is nine
    // national, so this is a Cairo number with an extra digit
    expect(egyptE164('02212345678'), isNull);
    expect(egyptE164('+20 2 2123 45678'), isNull);
    // and only Alexandria has the eight-digit national form, so an eight-digit
    // number on another area code is one digit short
    expect(egyptE164('068123456'), isNull);
  });

  test('a governorate landline with a three-digit area code works', () {
    // 045 plus seven digits is nine national digits, the common governorate
    // shape, and it must keep working from both spellings
    expect(egyptE164('045 123 4567'), '20451234567');
    expect(egyptE164('+20 45 123 4567'), '20451234567');
  });

  test('a WhatsApp message is prefilled', () {
    final uri = Uri.parse(whatsAppUri('01001234567', text: 'مرحبا')!);
    expect(uri.host, 'wa.me');
    expect(uri.queryParameters['text'], 'مرحبا');
  });

  test('a country code written with the trunk 0 still reads', () {
    // "+20 0100 123 4567" is how Egyptians write a mobile with the code in
    // front; refusing it left that shop with no Call and no WhatsApp at all
    expect(egyptE164('+20 0100 123 4567'), '201001234567');
    expect(egyptE164('+20 01001234567'), '201001234567');
    expect(telUri('+20 0100 123 4567'), 'tel:+201001234567');
    expect(whatsAppUri('+20 0100 123 4567'), 'https://wa.me/201001234567');
  });

  test('a national number with a leading zero is refused', () {
    // 20 plus a national number that starts with 0 is not a number any
    // Egyptian dials; the link built from it rings a stranger
    expect(egyptE164('20012345678'), isNull);
    expect(egyptE164('+20 0 1234 5678'), isNull);
    expect(telUri('20012345678'), isNull);
  });

  test('WhatsApp is a mobile only, never a landline', () {
    // 02 2345 6789 is a Cairo landline: wa.me would open a chat nobody is on,
    // so the page offers Call alone
    expect(isEgyptMobile('0100 123 4567'), isTrue);
    expect(isEgyptMobile('+20 100 123 4567'), isTrue);
    expect(isEgyptMobile('0223456789'), isFalse);
    expect(isEgyptMobile(''), isFalse);
    expect(whatsAppUri('0223456789'), isNull);
    expect(telUri('0223456789'), 'tel:+20223456789');
  });
}
