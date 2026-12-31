// The lines the customer-voice pass rewrote, in both languages, kept in
// one place so the next pass (the Arabic one) edits the words here
// rather than inside the test that reads them.

// English, exactly as the ARB ships it.
const copyEn = <String, String>{
  'loadError': "Your orders aren't showing right now. Try again.",
  'orderAgainUnavailable': "This order can't be reordered.",
  'cancelFailed': "We can't tell yet whether that went through. Open the order again to see where it stands before you assume it's cancelled.",
  'stepRejected': "Not accepted by the shop",
  'vendorCountLabel': "{count, plural, =1{{countText} shop} other{{countText} shops}}",
  'activeOrderMeta': "{vendors} · {items} · {payment}",
  'cancelConfirmBody': "The whole order is cancelled, for every shop.",
  'cashCheckBag': "Check the bag before you pay. If something's missing or wrong, refuse it and don't pay for it.",
  'activeOrderTitle': "Order #{orderId} · {status}",
};

/// Arabic, exactly as the ARB ships it.
const copyAr = <String, String>{
  'loadError': "طلباتك مش ظاهرة دلوقتي. جرّب تاني.",
  'orderAgainUnavailable': "الطلب ده مش هينفع يتطلب تاني.",
  'cancelFailed': "لسه مش عارفين الطلب اتلغى ولا لأ. افتح الطلب تاني عشان تشوف وصل لفين قبل ما تفترض إنه اتلغي.",
  'stepRejected': "المحل رفضه",
  'vendorCountLabel': "{count, plural, =1{محل واحد} =2{محلين} few{{countText} محلات} many{{countText} محلًا} other{{countText} محل}}",
  'activeOrderMeta': "{vendors} · {items} · {payment}",
  'cancelConfirmBody': "الطلب كله هيتلغي، لكل المحلات.",
  'cashCheckBag': "اتأكد من الشنطة قبل ما تدفع. حاجة ناقصة أو غلط؟ ارفضها ومتدفعش عنها.",
  'activeOrderTitle': "طلب رقم {orderId} · {status}",
};
