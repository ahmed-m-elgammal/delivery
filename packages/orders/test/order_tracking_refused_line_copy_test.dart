import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/src/presentation/widgets/not_coming_line.dart';

import 'order_tracking_refused_line_support.dart';
import 'order_tracking_screen_support.dart';

/// Which sentence the line says, for each ending (Ali, 30 Dec 2026).
///
/// The screen tests in order_tracking_refused_line_test.dart prove the line
/// reaches the screen; these prove the sentence is the right one, in both
/// languages. No sentence carries a number: the money card below is the one
/// place the screen states a figure.
void main() {
  late OrdersLocalizations en;
  late OrdersLocalizations ar;
  setUpAll(() async {
    en = await enLocalizations();
    ar = await OrdersLocalizations.delegate.load(const Locale('ar'));
  });

  test('a shop that refused is named, and the part is off the order', () {
    expect(
      notComingLine(en, [rejectedShop('Al Nour Market')], 'en'),
      "Al Nour Market didn't accept. That part is off your order.",
    );
    expect(
      notComingLine(
        en,
        [rejectedShop('Al Nour Market'), rejectedShop('Rokna Cafe')],
        'en',
      ),
      "Al Nour Market and Rokna Cafe didn't accept. "
      'Those parts are off your order.',
    );
  });

  test('a customer refusal is the customer\'s, not the shop\'s', () {
    expect(
      notComingLine(en, [refusedShop('Rokna Cafe')], 'en'),
      'You refused delivery from Rokna Cafe.',
    );
    expect(
      notComingLine(
        en,
        [refusedShop('Rokna Cafe'), refusedShop('Al Nour Market')],
        'en',
      ),
      'You refused delivery from Rokna Cafe and Al Nour Market.',
    );
  });

  test('another ending says only that it is not coming', () {
    expect(
      notComingLine(en, [cancelledShop('Pizza Corner')], 'en'),
      "Pizza Corner isn't coming.",
    );
    expect(
      notComingLine(
        en,
        [cancelledShop('Pizza Corner'), cancelledShop('Rokna Cafe')],
        'en',
      ),
      "Pizza Corner and Rokna Cafe aren't coming.",
    );
  });

  test('a mixed order takes the neutral sentence, blaming no side', () {
    final line = notComingLine(
      en,
      [rejectedShop('Al Nour Market'), refusedShop('Rokna Cafe')],
      'en',
    );
    expect(line, "Al Nour Market and Rokna Cafe aren't coming.");
  });

  test('no sentence carries a number, charged or not', () {
    final lines = [
      notComingLine(en, [rejectedShop('Al Nour Market')], 'en'),
      notComingLine(en, [refusedShop('Rokna Cafe', chargedFood: 8000)], 'en'),
      notComingLine(en, [cancelledShop('Pizza Corner')], 'en'),
      notComingLine(ar, [refusedShop('روكنا كافيه', chargedFood: 8000)], 'ar'),
      notComingLine(ar, [rejectedShop('سوبر ماركت النور')], 'ar'),
    ];
    for (final line in lines) {
      expect(line, isNot(contains('EGP')));
      expect(line, isNot(contains('ج.م')));
      expect(RegExp(r'\d').hasMatch(line), isFalse, reason: line);
    }
  });

  test('Arabic: the shop refused, singular and plural agreement', () {
    expect(
      notComingLine(ar, [rejectedShop('سوبر ماركت النور')], 'ar'),
      'سوبر ماركت النور مقبلش. الجزء ده اتشال من إجمالي طلبك.',
    );
    // the join is the fiddly part: two names, the second introduced by waw
    expect(
      notComingLine(
        ar,
        [rejectedShop('سوبر ماركت النور'), rejectedShop('روكنا كافيه')],
        'ar',
      ),
      'سوبر ماركت النور وروكنا كافيه مقبلوش. '
      'الطلبات دي اتشالت من إجمالي طلبك.',
    );
  });

  test('Arabic: the customer refused, in the app\'s second person', () {
    expect(
      notComingLine(ar, [refusedShop('سوبر ماركت النور')], 'ar'),
      'رفضت استلام الطلب من سوبر ماركت النور.',
    );
    expect(
      notComingLine(
        ar,
        [refusedShop('سوبر ماركت النور'), refusedShop('روكنا كافيه')],
        'ar',
      ),
      'رفضت استلام الطلب من سوبر ماركت النور وروكنا كافيه.',
    );
  });

  test('Arabic: another ending, one and several', () {
    expect(
      notComingLine(ar, [cancelledShop('بيتزا كورنر')], 'ar'),
      'بيتزا كورنر مش جاي.',
    );
    expect(
      notComingLine(ar, [cancelledShop('بيتزا كورنر'), cancelledShop('روكنا كافيه')], 'ar'),
      'بيتزا كورنر وروكنا كافيه مش جايين.',
    );
  });
}
