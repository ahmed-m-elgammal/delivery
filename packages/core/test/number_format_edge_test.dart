import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppNumberFormat.integer', () {
    test('keeps Latin digits for English and other non-Arabic locales', () {
      expect(AppNumberFormat.integer(1234, 'en'), '1234');
      expect(AppNumberFormat.integer(7, 'fr'), '7');
    });

    test('keeps Western digits in Arabic too (Ali, 4 Dec)', () {
      expect(AppNumberFormat.integer(1234567890, 'ar'), '1234567890');
      expect(AppNumberFormat.integer(45, 'ar_EG'), '45');
      expect(AppNumberFormat.integer(45, 'ar-EG'), '45');
    });

    test('handles zero and negatives', () {
      expect(AppNumberFormat.integer(0, 'ar'), '0');
      expect(AppNumberFormat.integer(-5, 'ar'), '-5');
      expect(AppNumberFormat.integer(-5, 'en'), '-5');
    });
  });

  group('AppNumberFormat.orderCode', () {
    test('pads the server number to six digits, and follows it past six', () {
      expect(AppNumberFormat.orderCode(1), 'MK-000001');
      expect(AppNumberFormat.orderCode(123), 'MK-000123');
      expect(AppNumberFormat.orderCode(123456), 'MK-123456');
      // 0134's lpad grows with the number rather than truncating it, which
      // would print a wrong code on the order that printed it
      expect(AppNumberFormat.orderCode(1234567), 'MK-1234567');
    });

    test('the legacy code is the pre-0134 shape the admin search matches', () {
      expect(
        AppNumberFormat.legacyOrderCode('1d468147-0000-4000-8000-000000000001'),
        'MK-1D4681',
      );
      // order_code_legacy takes the first six characters of the dashless id
      expect(AppNumberFormat.legacyOrderCode('ab-cd-ef-01'), 'MK-ABCDEF');
      expect(AppNumberFormat.legacyOrderCode('abc'), 'MK-ABC');
    });
  });

  group('AppNumberFormat.digitsOf', () {
    test('keeps the caller\'s separators and precision in Arabic too', () {
      expect(AppNumberFormat.digitsOf('1,250.50', 'ar'), '1,250.50');
      expect(AppNumberFormat.digitsOf('0.00', 'ar'), '0.00');
    });

    test('leaves non-digit text and empty input alone', () {
      expect(AppNumberFormat.digitsOf('', 'ar'), '');
      expect(AppNumberFormat.digitsOf('EGP', 'ar'), 'EGP');
      expect(AppNumberFormat.digitsOf('12 EGP', 'ar'), '12 EGP');
    });

    test('is the identity for English', () {
      expect(AppNumberFormat.digitsOf('1,250.50', 'en'), '1,250.50');
    });

    test('Arabic-Indic digits become Western ones', () {
      expect(AppNumberFormat.digitsOf('١٢٣', 'ar'), '123');
      expect(AppNumberFormat.digitsOf('١٬٢٥٠٫٥٠', 'ar'), '1٬250٫50');
      // the extended range some Persian-influenced locales use
      expect(AppNumberFormat.digitsOf('۱۲۳', 'ar'), '123');
      // the separators the caller chose are never touched
      expect(AppNumberFormat.digitsOf('٥ ديسمبر', 'ar'), '5 ديسمبر');
    });

    test('an empty locale string is fine', () {
      expect(AppNumberFormat.digitsOf('123', ''), '123');
    });
  });

  group('AppNumberFormat.metres', () {
    test('a short distance is whole metres, never a fraction', () {
      expect(AppNumberFormat.metres(800, 'en'), '800');
      expect(AppNumberFormat.metres(0, 'en'), '0');
      expect(AppNumberFormat.metres(949.6, 'en'), '950');
    });

    test('Arabic reads the same digits (Ali, 4 Dec)', () {
      expect(AppNumberFormat.metres(800, 'ar'), '800');
    });

    test('the kilometre formatter still answers for a kilometre and over', () {
      // the pair the card switches on: 999 prints metres, 1000 prints km
      expect(AppNumberFormat.metres(999, 'en'), '999');
      expect(AppNumberFormat.kilometres(1000, 'en'), '1.0');
    });
  });

  group('AppNumberFormat.egpFromPiasters', () {
    test('whole pounds render without decimals', () {
      expect(AppNumberFormat.egpFromPiasters(1000, 'en'), '10');
      expect(AppNumberFormat.egpFromPiasters(0, 'en'), '0');
      expect(AppNumberFormat.egpFromPiasters(1500, 'en'), '15');
    });

    test('piasters render with two decimals', () {
      expect(AppNumberFormat.egpFromPiasters(550, 'en'), '5.50');
      expect(AppNumberFormat.egpFromPiasters(505, 'en'), '5.05');
    });

    test('Arabic prices use Western digits too (Ali, 4 Dec)', () {
      expect(AppNumberFormat.egpFromPiasters(1000, 'ar'), '10');
      expect(AppNumberFormat.egpFromPiasters(550, 'ar_EG'), '5.50');
    });

    test('handles negatives', () {
      expect(AppNumberFormat.egpFromPiasters(-1000, 'en'), '-10');
      expect(AppNumberFormat.egpFromPiasters(-550, 'ar'), '-5.50');
    });
  });
}
