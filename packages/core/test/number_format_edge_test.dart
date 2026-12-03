import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppNumberFormat.integer', () {
    test('keeps Latin digits for English and other non-Arabic locales', () {
      expect(AppNumberFormat.integer(1234, 'en'), '1234');
      expect(AppNumberFormat.integer(7, 'fr'), '7');
    });

    test('uses Arabic-Indic digits for every Arabic locale variant', () {
      expect(AppNumberFormat.integer(1234567890, 'ar'), '١٢٣٤٥٦٧٨٩٠');
      expect(AppNumberFormat.integer(45, 'ar_EG'), '٤٥');
      expect(AppNumberFormat.integer(45, 'ar-EG'), '٤٥');
    });

    test('handles zero and negatives', () {
      expect(AppNumberFormat.integer(0, 'ar'), '٠');
      expect(AppNumberFormat.integer(-5, 'ar'), '-٥');
      expect(AppNumberFormat.integer(-5, 'en'), '-5');
    });
  });

  group('AppNumberFormat.digitsOf', () {
    test('converts digits only and keeps separators and precision', () {
      expect(AppNumberFormat.digitsOf('1,250.50', 'ar'), '١,٢٥٠.٥٠');
      expect(AppNumberFormat.digitsOf('0.00', 'ar'), '٠.٠٠');
    });

    test('leaves non-digit text and empty input alone', () {
      expect(AppNumberFormat.digitsOf('', 'ar'), '');
      expect(AppNumberFormat.digitsOf('EGP', 'ar'), 'EGP');
      expect(AppNumberFormat.digitsOf('12 EGP', 'ar'), '١٢ EGP');
    });

    test('is the identity for English', () {
      expect(AppNumberFormat.digitsOf('1,250.50', 'en'), '1,250.50');
    });

    test('is idempotent: already Arabic digits stay unchanged', () {
      const arabic = '١٢٣';
      expect(AppNumberFormat.digitsOf(arabic, 'ar'), arabic);
    });

    test('an empty locale string is not treated as Arabic', () {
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

    test('Arabic locales get Arabic-Indic digits', () {
      expect(AppNumberFormat.egpFromPiasters(1000, 'ar'), '١٠');
      expect(AppNumberFormat.egpFromPiasters(550, 'ar_EG'), '٥.٥٠');
    });

    test('handles negatives', () {
      expect(AppNumberFormat.egpFromPiasters(-1000, 'en'), '-10');
      expect(AppNumberFormat.egpFromPiasters(-550, 'ar'), '-٥.٥٠');
    });
  });
}
