import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// The backend stores ASCII digits only (0039:145-149, 0175:105-109). These are
/// the digit shapes an Arabic or full-width keyboard produces, so a number
/// typed on one was refused with no way to learn why.
void main() {
  test('Arabic-Indic digits become ASCII', () {
    expect(normalizedPhoneDigits('٠١٠٠٠٠٠٠٠٠١'), '01000000001');
  });

  test('Extended Arabic-Indic digits become ASCII', () {
    expect(normalizedPhoneDigits('۰۱۰۰۰۰۰۰۰۰۱'), '01000000001');
  });

  test('full-width digits become ASCII', () {
    expect(normalizedPhoneDigits('０１００００００００１'), '01000000001');
  });

  test('an ASCII number is left exactly as it is', () {
    expect(normalizedPhoneDigits('01000000001'), '01000000001');
    expect(normalizedPhoneDigits('+20 100 000 0001'), '+20 100 000 0001');
  });

  test('the server rule decides what is sendable', () {
    // the same rule save_profile and add_address apply: 7 to 15 ASCII digits
    // once spaces, dashes and a plus are gone
    expect(isSendablePhone('01000000001'), isTrue);
    expect(isSendablePhone('010 0000 0001'), isTrue);
    expect(isSendablePhone('+20-100-000-0001'), isTrue);
    expect(isSendablePhone('٠١٠٠٠٠٠٠٠٠١'), isTrue);
    expect(isSendablePhone('123456'), isFalse);
    expect(isSendablePhone('1234567890123456'), isFalse);
    expect(isSendablePhone(''), isFalse);
    expect(isSendablePhone('0100000000a'), isFalse);
  });
}
