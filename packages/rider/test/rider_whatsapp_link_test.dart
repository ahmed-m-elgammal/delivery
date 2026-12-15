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
      // A country code with neither a plus nor a 00 in front still works when
      // what follows is a mobile: the digits are the same number either way.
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

    test('an extension is not glued onto the number', () {
      expect(
        riderWhatsAppLink('01012345678 ext 42'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('0101 234 5678 x42'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('01012345678#42'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('+20 10 1234 5678 extension 42'),
        Uri.parse('https://wa.me/201012345678'),
      );
    });

    test('a trunk zero in brackets after the country code is dropped', () {
      expect(
        riderWhatsAppLink('+20 (0)10 1234 5678'),
        Uri.parse('https://wa.me/201012345678'),
      );
      // and the same number with the zero written without brackets, which
      // WhatsApp tolerates: it used to open the right chat, so it still does
      expect(
        riderWhatsAppLink('+20 010 1234 5678'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('+2001012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
      expect(
        riderWhatsAppLink('+20(0)1012345678'),
        Uri.parse('https://wa.me/201012345678'),
      );
    });

    test('a Cairo landline has no chat, so it has no link', () {
      // A branch phone can be a landline. +20 2 ... in Cairo, +20 3 ... in
      // Giza: wa.me would open a chat nobody reads, so the button stays away.
      expect(riderWhatsAppLink('+20223456789'), isNull);
      expect(riderWhatsAppLink('0223456789'), isNull);
      expect(riderWhatsAppLink('+2033456789'), isNull);
      // and a mobile beside it still works
      expect(
        riderWhatsAppLink('+201012345678'),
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
