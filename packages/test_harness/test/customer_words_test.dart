import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The shop-word list every customer-copy guard imports. It is checked here
/// once, so a guard in any package inherits the check instead of repeating it,
/// and a form added to the list is a form every guard starts catching.
void main() {
  test('every way a line could name a shop is caught', () {
    const wrong = [
      'متجر',
      'المتجر',
      'متاجر',
      'المتاجر',
      'سوق',
      'السوق',
      'أسوق',
      'أسواق',
      'الأسواق',
    ];
    for (final form in wrong) {
      expect(
        shopWordsAr.any(form.contains),
        isTrue,
        reason: '$form slips through the list',
      );
      expect(
        shopWordAr.hasMatch(form),
        isTrue,
        reason: '$form slips through the pattern the guards use',
      );
    }
  });

  test('the word the app does use is not caught', () {
    for (final form in shopWordOkAr) {
      expect(
        shopWordAr.hasMatch(form),
        isFalse,
        reason: '$form is the word we want and the list bans it',
      );
    }
  });
}
