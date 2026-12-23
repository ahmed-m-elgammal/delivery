import 'package:balance/src/domain/wallet_number.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shape of a wallet number, checked on the phone before the request is
/// sent. The database refuses the same shape (0305) with the same code, so
/// these cases and the server's must agree.
void main() {
  test(
    'every network an Egyptian wallet number can start with is accepted',
    () {
      for (final prefix in const ['010', '011', '012', '015']) {
        expect(
          walletNumberOf('${prefix}12345678'),
          '${prefix}12345678',
          reason: '$prefix is a wallet prefix',
        );
      }
    },
  );

  test('a prefix the wallet network does not carry is refused', () {
    for (final prefix in const ['013', '014', '016', '019', '000']) {
      expect(walletNumberOf('${prefix}12345678'), isNull, reason: prefix);
    }
  });

  test('a number that is not eleven digits is refused', () {
    expect(walletNumberOf('0101234567'), isNull, reason: 'ten digits');
    expect(walletNumberOf('010123456789'), isNull, reason: 'twelve digits');
    expect(walletNumberOf(''), isNull);
    expect(
      walletNumberOf('0101234567a'),
      isNull,
      reason: 'a letter is not a digit',
    );
    expect(
      walletNumberOf('+201012345678'),
      isNull,
      reason: 'the country code is not the wallet number',
    );
  });

  test('Arabic-Indic digits are the same number as Western ones', () {
    expect(walletNumberOf('٠١٠١٢٣٤٥٦٧٨'), '01012345678');
    expect(walletNumberOf('۰۱۰۱۲۳۴۵۶۷۸'), '01012345678');
  });

  test('the spaces and dashes a person types between groups are dropped', () {
    expect(walletNumberOf(' 010 1234 5678 '), '01012345678');
    expect(walletNumberOf('010-1234-5678'), '01012345678');
  });
}
