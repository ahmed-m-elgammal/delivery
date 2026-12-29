import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A customer is never told about the platform's own problems (Ali, 29 Dec
/// 2026): no internal counts, no gap reports, no system state, no reason that is
/// really about the app rather than about their order.
///
/// The rule is checked against the ARB files themselves, so a key added next
/// month is covered the day it lands, and against the sentences that were
/// rewritten, so the words Ali approved cannot drift back.
void main() {
  final en = _arb('lib/l10n/cart_en.arb');
  final ar = _arb('lib/l10n/cart_ar.arb');

  group('the cart and the checkout talk about the order', () {
    test('English names no internals', () {
      final hits = _hits(en, _enBanned);
      expect(
        hits,
        isEmpty,
        reason: 'These lines explain the app instead of the order:\n'
            '${hits.join('\n')}',
      );
    });

    test('Arabic names no internals', () {
      final hits = _hits(ar, _arBanned);
      expect(
        hits,
        isEmpty,
        reason: 'These lines explain the app instead of the order:\n'
            '${hits.join('\n')}',
      );
    });

    test('every English line has an Arabic one, and neither is the other', () {
      expect(ar.keys.toSet(), en.keys.toSet(), reason: 'keys differ');
      // a line made only of placeholders and separators ("{amount} {currency}")
      // reads the same in both languages and has no words to translate
      final copied = [
        for (final key in en.keys)
          if (en[key] == ar[key] && RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(_bare(en[key]!)))
            '$key: ${en[key]}',
      ];
      expect(copied, isEmpty, reason: 'untranslated:\n${copied.join('\n')}');
    });

    test('Arabic carries no Latin letters outside its placeholders', () {
      final hits = [
        for (final entry in ar.entries)
          if (RegExp('[A-Za-z]').hasMatch(_bare(entry.value)))
            '${entry.key}: ${entry.value}',
      ];
      expect(hits, isEmpty, reason: 'Latin in the Arabic:\n${hits.join('\n')}');
    });
  });

  group('the sentences Ali read, in both languages', () {
    for (final entry in _copy.entries) {
      test(entry.key, () {
        expect(en[entry.key], entry.value.$1, reason: '${entry.key} (en)');
        expect(ar[entry.key], entry.value.$2, reason: '${entry.key} (ar)');
      });
    }
  });
}

/// Phrases that only make sense to whoever built the app. English first.
const _enBanned = <String>[
  'map point',
  'not supported',
  'in the app yet',
  "couldn't be read",
  "couldn't tell",
  'idempotency',
  'vendor',
  'we are confirming',
  'price your order',
  'pricing your order',
  'the server',
  'system',
  'could not save',
  'no point to open',
  "map isn't available",
  'distance for this order',
];

/// The same, in the Arabic the app ships.
const _arBanned = <String>[
  'نظام',
  'السيرفر',
  'مش مدعوم',
  'مقدرناش نقرا',
  'مش عارفين إذا',
  'الخريطة مش متاحة',
  'مفيش نقطة نفتح',
  'نقطة على الخريطة',
  'أكتر من اللي الطلب الواحد بياخدهم',
  'مش بتنفع تتطلب من التطبيق',
];

/// What each rewritten line says now. Placeholders stay as the ARB writes them.
const _copy = <String, (String, String)>{
  'orderPlacedMessage': (
    "The shop will confirm your order in a moment. Your order number is "
        "{orderNumber}.",
    'المحل هيتأكد من طلبك بعد شوية. رقم طلبك {orderNumber}.',
  ),
  'orderPlacedMessageWithTotal': (
    "The shop will confirm your order in a moment. Your order number is "
        "{orderNumber}. You pay {total} in cash.",
    'المحل هيتأكد من طلبك بعد شوية. رقم طلبك {orderNumber}. هتدفع {total} كاش.',
  ),
  'orderPlacedTotalChanged': (
    "That's a little different from the total you saw. This is the one you pay.",
    'ده مختلف شوية عن الإجمالي اللي شفته. ده اللي هتدفعه.',
  ),
  'orderPlaceFailed': (
    "Your order didn't go through, and nothing was charged. Try again.",
    'طلبك ما اتبعتش، ومتحسبش عليك حاجة. جرّب تاني.',
  ),
  'orderErrorVendorBusy': (
    "The shop is busy right now, so your order didn't go through. Try again in "
        "a few minutes.",
    'المحل مشغول دلوقتي، فطلبك ما اتبعتش. جرّب تاني بعد كام دقيقة.',
  ),
  'orderErrorVendorClosed': (
    "The shop is closed right now, so your order didn't go through. Try again "
        "when it opens.",
    'المحل قافل دلوقتي، فطلبك ما اتبعتش. جرّب تاني لما يفتح.',
  ),
  'orderErrorVendorUnavailable': (
    "The shop can't take orders right now. Your cart is still here.",
    'المحل مش بياخد طلبات دلوقتي. سلتك لسه زي ما هي.',
  ),
  'orderErrorItemUnavailable': (
    "One of your items isn't available right now. We took it out of your cart, "
        "so check the items and place the order again.",
    'صنف من اللي اخترته مش متاح دلوقتي. شلناه من سلتك، فبص على الأصناف واطلب '
        'تاني.',
  ),
  'orderErrorItemNotFound': (
    "One of your items isn't on the menu any more. We took it out of your cart, "
        "so check the items and place the order again.",
    'صنف من اللي اخترته بقى مش في المنيو. شلناه من سلتك، فبص على الأصناف واطلب '
        'تاني.',
  ),
  'orderErrorWeightItem': (
    "This item is sold by weight, so it can't be part of this order. Take it "
        "out and place the rest.",
    'الصنف ده بيتوزن، فمش بينفع يبقى في الطلب. شيله واطلب الباقي.',
  ),
  'orderErrorOutstandingDebt': (
    "There's an unpaid amount on your account, so this order can't go through "
        "yet. Call us and we'll sort it out.",
    'عليك مبلغ لسه متدفعش، فالطلب مش هينفع يتبعت دلوقتي. كلّمنا وهنظبطه.',
  ),
  'orderErrorTooManyVendors': (
    "This order has too many shops in it. Take one shop out to place the rest, "
        "then order from it separately.",
    'الطلب فيه محلات أكتر من اللازم. شيل محل واحد عشان تطلب الباقي، وبعدها اطلب '
        'منه لوحده.',
  ),
  'orderErrorMixedDeliveryModes': (
    "These shops can't be in the same order. Place them one at a time.",
    'المحلات دي مش بتنفع في نفس الطلب. اطلب من كل واحد لوحده.',
  ),
  'orderErrorPickupOneVendor': (
    "Pickup is from one shop at a time. Take the other shops out to collect "
        "this order.",
    'الاستلام من محل واحد بس. شيل المحلات التانية عشان تستلم الطلب ده.',
  ),
  'pickupBlockedOneVendor': (
    "Pickup is from one shop at a time. Take the other shops out of the cart.",
    'الاستلام من محل واحد بس. شيل المحلات التانية من السلة.',
  ),
  'pickupBlockedNoBranch': (
    'This shop has nowhere to collect from yet.',
    'المحل ده لسه مفيش فرع تستلم منه.',
  ),
  'orderErrorOneHomeKitchen': (
    "Home food comes on its own. Take the other shop out, or order from it "
        "separately.",
    'الأكل البيتي بيجي لوحده. شيل المحل التاني، أو اطلب منه لوحده.',
  ),
  'orderErrorInvalidLines': (
    'Your cart needs another look. Check the items and place the order again.',
    'سلتك محتاجة نظرة تانية. راجع الأصناف وأكّد الطلب تاني.',
  ),
  'orderErrorInvalidIdempotencyKey': (
    "That tap didn't go through, and nothing was ordered. Tap confirm again.",
    'الضغطة دي ما اتبعتتش، ومفيش طلب اتسجل. اضغط «أكّد» تاني.',
  ),
  'orderErrorInvalidFulfilment': (
    'Choose delivery or pickup for this order, then try again.',
    'اختار توصيل ولا استلام للطلب ده، وبعدها جرّب تاني.',
  ),
  'orderErrorProfileIncomplete': (
    "We still need your name and mobile number before this order can go "
        "through.",
    'لسه محتاجين اسمك ورقم موبايلك قبل ما الطلب يتبعت.',
  ),
  'orderErrorAddressNoPoint': (
    "This address can't be delivered to as it is. Put its pin on the map, or "
        "pick another address.",
    'العنوان ده مش هينفع يتوصّل كده. حدد مكانه على الخريطة، أو اختار عنوان تاني.',
  ),
  'orderErrorOptionUnavailable': (
    'One of the choices on this item is sold out. Pick another one.',
    'اختيار من اختيارات الصنف خلص. اختار غيره.',
  ),
  'orderErrorSlotTooFar': (
    'That time is past tonight. Pick an earlier one.',
    'الوقت ده بعد النهاردة. اختار وقت أقرب.',
  ),
  'pricingWaiting': (
    'Working out your total...',
    'بنحسب إجمالي طلبك...',
  ),
  'pricingFailed': (
    "We couldn't get your total just now. Check your connection and try again.",
    'معرفناش نجيب الإجمالي دلوقتي. اتأكد من النت وجرّب تاني.',
  ),
  'quoteRefusedUnknown': (
    "We couldn't get your total just now. Try again in a moment.",
    'معرفناش نجيب الإجمالي دلوقتي. جرّب تاني بعد شوية.',
  ),
  'quoteErrorNoPoint': (
    "We can't deliver to this address right now. Try another address, or try "
        "again in a little while.",
    'مش قادرين نوصّل للعنوان ده دلوقتي. جرّب عنوان تاني، أو جرّب تاني بعد شوية.',
  ),
  'quoteErrorItemUnavailable': (
    "One of your items isn't available right now. Check the items and try "
        "again.",
    'صنف في سلتك مش متاح دلوقتي. بص على الأصناف وجرّب تاني.',
  ),
  'quoteErrorInvalidLines': (
    'Your cart needs another look. Check the items and try again.',
    'سلتك محتاجة نظرة تانية. راجع الأصناف وجرّب تاني.',
  ),
  'quoteErrorSignedOut': (
    'Sign in again to see your total.',
    'سجّل دخول تاني عشان تشوف الإجمالي.',
  ),
  'cartNotSavedOnDevice': (
    "Your cart didn't save on this phone. It may come back next time you open "
        "the app.",
    'سلتك ما اتحفظتش على الموبايل. ممكن ترجع تاني لما تفتح التطبيق.',
  ),
  'pinMapEmptyTitle': (
    "The map isn't opening right now. Type your address instead.",
    'الخريطة مش فاتحة دلوقتي. اكتب عنوانك بدلها.',
  ),
  'pinMapNoPointTitle': (
    "There's no spot on the map for this address yet. Type the address instead.",
    'لسه مفيش مكان على الخريطة للعنوان ده. اكتب العنوان بدل كده.',
  ),
  'pinOutsideMap': (
    'That spot is off the map. Move the pin closer to your street.',
    'النقطة دي برّه الخريطة. قرّب الدبوس من شارعك.',
  ),
  'addressNoPointNote': (
    "The rider won't get directions to your door, so they'll call you when they "
        "arrive.",
    'الطيار مش هيوصله اتجاهات لبابك، فهيتصل بيك لما يوصل.',
  ),
  'addressLocationHint': (
    "The rider drives to the pin on the map. Type the address, then tap Use my "
        "current location.",
    'الطيار بيمشي على الدبوس اللي على الخريطة. اكتب العنوان وبعدها اضغط «استخدم '
        'موقعي الحالي».',
  ),
  'addressesLoadFailed': (
    "Your saved addresses aren't showing right now. Try again.",
    'عناوينك المحفوظة مش ظاهرة دلوقتي. جرّب تاني.',
  ),
  'profileErrorStatusFailed': (
    "Your details aren't loading right now. Try again.",
    'بياناتك مش بتظهر دلوقتي. جرّب تاني.',
  ),
  'promoNeedsPrice': (
    'You can add a code once your total is ready.',
    'تقدر تضيف كود لما الإجمالي يبقى جاهز.',
  ),
  'cartLinesUpdated': (
    'Prices or items changed since you added them. Have a look before you order.',
    'فيه أسعار أو أصناف اتغيرت بعد ما ضفتها. بص عليها قبل ما تطلب.',
  ),
  'promoErrorAlreadyApplied': (
    'That code is already on this order. Your cart is still here, without the '
        'discount.',
    'الكود ده متطبق على الطلب ده بالفعل. سلتك زي ما هي، من غير الخصم.',
  ),
  'locationUnavailable': (
    "We can't find where you are. Turn on location for the app and try again.",
    'مش لاقيين مكانك. افتح خدمة الموقع للتطبيق وجرّب تاني.',
  ),
};

Map<String, String> _arb(String path) {
  final raw = json.decode(File(path).readAsStringSync()) as Map<String, Object?>;
  return {
    for (final entry in raw.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value! as String,
  };
}

/// A line without its placeholders: `{count, plural, one{1 item} other{...}}`
/// keeps its words and loses the expression, so a plural branch is not read as
/// Latin in the Arabic and a `{vendor}` placeholder is not read as the word.
String _bare(String value) {
  final out = StringBuffer();
  var depth = 0;
  for (final unit in value.codeUnits) {
    if (unit == 0x7B) {
      depth++;
    } else if (unit == 0x7D) {
      if (depth > 0) depth--;
    } else if (depth == 0) {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

List<String> _hits(Map<String, String> copy, List<String> banned) => [
  for (final entry in copy.entries)
    for (final phrase in banned)
      if (_bare(entry.value).toLowerCase().contains(phrase.toLowerCase()))
        '${entry.key}: "${entry.value}" ($phrase)',
];
