/// Phone links behind the vendor page's Call and WhatsApp buttons.
///
/// The branch phone arrives as the vendor typed it ("0100 123 4567",
/// "+20 100 123 4567", "00201001234567"), so the number is normalized in one
/// place: Egypt's country code is 20 and the local trunk 0 is dropped. These
/// are pure functions with no plugin behind them; the composition root opens
/// the uri, which is what keeps the catalog package free of platform calls.
///
/// The rule is a check, not a guess: a number that is not an Egyptian one
/// comes back null instead of being dressed up with Egypt's code. A vendor
/// whose number is abroad, or was typed with digits missing, then shows no
/// link rather than a link that rings a stranger.
library;

/// Digits only, with Egypt's country code in front, or null when the input is
/// not a number we can dial.
String? egyptE164(String? phone) {
  var digits = _asciiDigits(phone ?? '').replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return null;
  // 00 is the international prefix; the number after it already has a country
  if (digits.startsWith('00')) digits = digits.substring(2);
  // already international: 20 plus the national number, and the national
  // number has to be one of the shapes Egypt actually dials. A trunk 0 after
  // the country code ("+20 0100 123 4567") is how Egyptians write it, so one
  // leading zero is dropped before the shape is checked.
  if (digits.startsWith('20')) {
    var rest = digits.substring(2);
    if (rest.startsWith('0')) rest = rest.substring(1);
    final national = _national(rest);
    return national == null ? null : '20$national';
  }
  // a local number: the trunk 0 is not part of the international form
  if (digits.startsWith('0')) {
    final national = _national(digits.substring(1));
    return national == null ? null : '20$national';
  }
  // a mobile typed without the trunk 0: ten digits starting with 1
  if (_national(digits) != null && digits.length == 10 && digits.startsWith('1')) {
    return '20$digits';
  }
  // no country code and no trunk 0: a foreign number, which this app cannot
  // build a link for
  return null;
}

/// Egypt's national number, or null when the digits are not one of its shapes.
/// A mobile is ten digits and starts with 1. A landline never starts with 1 and
/// has eight or nine national digits, never ten: Alexandria (area 3) plus seven
/// is eight, and Cairo (2) or a governorate area code (68, 45, 95 ...) plus
/// seven is nine. Anything else has lost a digit or has one too many. A
/// national number never starts with 0: the trunk 0 belongs to the local form
/// only, so "20012345678" is not a number this app can dial.
String? _national(String national) {
  if (national.startsWith('0')) return null;
  if (national.length == 10 && national.startsWith('1')) return national;
  if (national.length == 8 && national.startsWith('3')) return national;
  if (national.length == 9 && !national.startsWith('1')) return national;
  return null;
}

/// Arabic-Indic and Eastern Arabic-Indic digits as ASCII, so a number typed on
/// an Arabic keyboard is read as the number it is.
String _asciiDigits(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// True when [phone] is an Egyptian mobile, the only shape WhatsApp reaches.
/// A landline's `wa.me` link opens a chat nobody is on, so the page offers no
/// WhatsApp button for one.
bool isEgyptMobile(String? phone) {
  final e164 = egyptE164(phone);
  if (e164 == null) return false;
  final national = e164.substring(2);
  return national.length == 10 && national.startsWith('1');
}

/// `tel:` uri for the Call button, or null when there is no number.
String? telUri(String? phone) {
  final e164 = egyptE164(phone);
  return e164 == null ? null : 'tel:+$e164';
}

/// `https://wa.me/` uri for the WhatsApp button, or null when there is no
/// number, or the number is not a mobile. A message is prefilled when [text] is
/// given.
String? whatsAppUri(String? phone, {String? text}) {
  final e164 = egyptE164(phone);
  if (e164 == null || !isEgyptMobile(phone)) return null;
  final base = 'https://wa.me/$e164';
  final body = (text ?? '').trim();
  return body.isEmpty ? base : '$base?text=${Uri.encodeComponent(body)}';
}
