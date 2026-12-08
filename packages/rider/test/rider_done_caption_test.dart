import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The caption under the net figure is the only sentence on the Done screen
/// that states arithmetic, so it is the only one that can be right in words and
/// wrong in fact. It lives in its own file because the view's test file is at
/// the 350-line cap and this gate is about copy, not layout.
///
/// Section 2 of docs/rider-earnings.md: the caption's terms and signs are the
/// expression `balance` is, collected - handed in - credited + paid out. The
/// layout pass shortened it to "Collected minus handed in, plus credits and
/// payouts", which adds the credits; on the frames' own fixture that sentence
/// was 94.00 away from the figure above it.
void main() {
  test('the caption keeps the balance identity whatever its words are', () {
    // Section 2: the caption's terms and signs are the expression `balance`
    // is: collected - handed in - credited + paid out. The layout pass
    // shortened this line to "Collected minus handed in, plus credits and
    // payouts", which adds the credits instead of taking them off; on the
    // frames' own fixture that sentence was 94.00 away from the figure above
    // it. This does not pin the wording, so Ali can reword the sentence: it
    // pins the arithmetic, which is the part a shorter sentence can get wrong.
    final en = jsonDecode(
      File('lib/l10n/rider_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final ar = jsonDecode(
      File('lib/l10n/rider_ar.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final caption = (en['riderDoneNetCaption'] as String).toLowerCase();
    for (final term in ['collect', 'handed in', 'credit', 'paid']) {
      expect(caption.contains(term), isTrue, reason: 'the caption names $term');
    }
    expect(
      'plus'.allMatches(caption).length,
      1,
      reason: 'exactly one term adds to the balance: the payout',
    );
    expect(
      caption.indexOf('plus'),
      greaterThan(caption.indexOf('credit')),
      reason: 'credits are subtracted, so the one plus comes after them',
    );
    expect(
      caption.indexOf('minus'),
      lessThan(caption.indexOf('credit')),
      reason: 'credits sit on the minus side of the sentence',
    );
    // Arabic says the same two words for the signs.
    final arabic = ar['riderDoneNetCaption'] as String;
    expect('زايد'.allMatches(arabic).length, 1, reason: 'one term adds');
    expect(
      arabic.indexOf('زايد'),
      greaterThan(arabic.indexOf('اتحسب')),
      reason: 'the credited term is subtracted, so زايد comes after it',
    );
    expect(
      arabic.indexOf('ناقص'),
      lessThan(arabic.indexOf('اتحسب')),
      reason: 'credits sit on the minus side of the Arabic sentence too',
    );
  });

}
