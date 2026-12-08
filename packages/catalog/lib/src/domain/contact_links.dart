/// Phone links behind the vendor page's Call and WhatsApp buttons.
///
/// The branch phone arrives as the vendor typed it ("0100 123 4567",
/// "+20 100 123 4567", "00201001234567"), so the number is normalized in one
/// place: Egypt's country code is 20 and the local trunk 0 is dropped. These
/// are pure functions with no plugin behind them; the composition root opens
/// the uri, which is what keeps the catalog package free of platform calls.
library;

/// Digits only, with Egypt's country code in front, or null when the input
/// carries no number at all.
String? egyptE164(String? phone) {
  var digits = (phone ?? '').replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return null;
  // 00 is the international prefix; the number after it already has a country
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.startsWith('20') && digits.length > 11) return digits;
  // the local trunk 0 is not part of the international number
  if (digits.startsWith('0')) return '20${digits.substring(1)}';
  return '20$digits';
}

/// `tel:` uri for the Call button, or null when there is no number.
String? telUri(String? phone) {
  final e164 = egyptE164(phone);
  return e164 == null ? null : 'tel:+$e164';
}

/// `https://wa.me/` uri for the WhatsApp button, or null when there is no
/// number. A message is prefilled when [text] is given.
String? whatsAppUri(String? phone, {String? text}) {
  final e164 = egyptE164(phone);
  if (e164 == null) return null;
  final base = 'https://wa.me/$e164';
  final body = (text ?? '').trim();
  return body.isEmpty ? base : '$base?text=${Uri.encodeComponent(body)}';
}
