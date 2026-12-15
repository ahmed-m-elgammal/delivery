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

    // Ali, 4 Dec: digits are Western in both languages, and a clock time is
    // where the rule was being broken - DateFormat.jm('ar') hands back «٧:١٢ م»
    // - so the one shared formatter flattens them rather than passing them on.
    test('Arabic-Indic digits handed in are rewritten to Western', () {
      expect(AppNumberFormat.digitsOf('١٢٣', 'ar'), '123');
      expect(AppNumberFormat.digitsOf('٧:١٢ م', 'ar'), '7:12 م');
      expect(AppNumberFormat.digitsOf('۱۲۳', 'ar'), '123');
    });

    test('an empty locale string is fine', () {
      expect(AppNumberFormat.digitsOf('123', ''), '123');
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
