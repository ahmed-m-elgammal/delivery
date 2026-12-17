import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a line with no letter in it is not an address', () {
    // the row that started this: digits and a dash, saved and ordered from
    expect(looksLikeAnAddress('25-'), isFalse);
    expect(looksLikeAnAddress('12345'), isFalse);
    expect(looksLikeAnAddress('-----'), isFalse);
    expect(looksLikeAnAddress(''), isFalse);
    expect(looksLikeAnAddress('   '), isFalse);
    expect(looksLikeAnAddress('+20 100'), isFalse);
    // [[:digit:]] in the database is ASCII only, so the Arabic-Indic digits
    // have to be refused by name or this line saves and an order goes out on it
    expect(looksLikeAnAddress('٢٥'), isFalse);
    expect(looksLikeAnAddress('۲۵'), isFalse);
    expect(looksLikeAnAddress('©©©'), isFalse);
  });

  test(
    'short real addresses are kept, which is why the rule counts letters',
    () {
      expect(looksLikeAnAddress('ش 9'), isTrue);
      expect(looksLikeAnAddress('بيت 4'), isTrue);
      expect(looksLikeAnAddress('Villa 7'), isTrue);
      expect(looksLikeAnAddress('ش ٢٥'), isTrue);
      expect(looksLikeAnAddress('12 Nile street'), isTrue);
      expect(looksLikeAnAddress('  12 Nile street  '), isTrue);
    },
  );

  test('the length limit is the database one', () {
    expect(looksLikeAnAddress('x' * 200), isTrue);
    expect(looksLikeAnAddress('x' * 201), isFalse);
  });
}
