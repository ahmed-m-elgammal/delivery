import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

/// The number on a rider card is whatever the customer typed at checkout or the
/// vendor saved on its branch, and `wa.me` takes it in one form only: digits,
/// country code first, no plus and no trunk zero. A link built from a national
/// number opens a chat with nobody, which looks exactly like a working button
/// until it is tapped.
void main() {
  group('riderWhatsAppLink', () {
    test('a national Egyptian number gets its country code', () {
      expect(
        riderWhatsAppLink('01012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
    });

    test('a number already in international form is left alone', () {
      expect(
        riderWhatsAppLink('+201012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('201012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
      // 00 is the international prefix a landline form still uses
      expect(
        riderWhatsAppLink('00201012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
    });

    test('spaces, dashes and brackets do not survive into the link', () {
      expect(
        riderWhatsAppLink('+20 101-234 5678'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('(010) 1234 5678'),
        Uri.parse('https://wa.me/201012345678'),
      );
    });

    test('a mobile number with its trunk zero already dropped still works', () {
      expect(
        riderWhatsAppLink('1012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
    });

    test('nothing to open is null, never a dead link', () {
      expect(riderWhatsAppLink(null), isNull);
      expect(riderWhatsAppLink(''), isNull);
      expect(riderWhatsAppLink('   '), isNull);
      expect(riderWhatsAppLink('not a number'), isNull);
      // too short to be a phone once the punctuation is gone
      expect(riderWhatsAppLink('12345'), isNull);
      // longer than E.164 allows
      expect(riderWhatsAppLink('+2010123456789012'), isNull);
    });

    test(
      'the country code is a parameter, so another market is not a rewrite',
      () {
        expect(
          riderWhatsAppLink('01012345678', countryCode: '44'),
          Uri.parse('https://wa.me/441012345678'),
        );
      },
    );
  });
}
