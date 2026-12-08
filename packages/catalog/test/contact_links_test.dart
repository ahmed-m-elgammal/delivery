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

  test('a WhatsApp message is prefilled', () {
    final uri = Uri.parse(whatsAppUri('01001234567', text: 'مرحبا')!);
    expect(uri.host, 'wa.me');
    expect(uri.queryParameters['text'], 'مرحبا');
  });
}
