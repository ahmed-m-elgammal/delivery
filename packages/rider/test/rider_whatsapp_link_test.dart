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
      // A country code with neither a plus nor a 00 in front is read as a
      // national number, and no Egyptian mobile looks like that: the button
      // stays away rather than guessing.
      expect(riderWhatsAppLink('201012345678'), isNull);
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

    test('a national number that is not an Egyptian mobile is null', () {
      // wa.me takes any digits and answers "invalid" at the other end, so the
      // button would be there and the chat would not open.
      expect(riderWhatsAppLink('5551234567'), isNull, reason: 'US national');
      expect(
        riderWhatsAppLink('09912345678'),
        isNull,
        reason: 'no such prefix',
      );
      expect(riderWhatsAppLink('0223456789'), isNull, reason: 'a landline');
      // the four mobile prefixes, with and without the trunk zero
      for (final prefix in ['10', '11', '12', '15']) {
        expect(
          riderWhatsAppLink('0${prefix}12345678'),
          Uri.parse('https://wa.me/20${prefix}12345678'),
        );
        expect(
          riderWhatsAppLink('${prefix}12345678'),
          Uri.parse('https://wa.me/20${prefix}12345678'),
        );
      }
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
