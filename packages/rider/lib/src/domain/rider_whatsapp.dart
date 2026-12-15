/// The WhatsApp link for a phone number, in the international form `wa.me`
/// needs.
///
/// The numbers on a rider card arrive as they were typed: the customer's at
/// checkout (`orders.address_phone`, which 0156 only checks for digits) and the
/// vendor's on its branch. Neither is guaranteed to carry a country code, and
/// `01012345678` and `+201012345678` are the same phone. `wa.me` wants digits
/// only, country code first, no plus and no trunk zero, so a national number is
/// turned into the international one here.
///
/// A number with no country code is read as Egyptian, and only as the mobile
/// form Egypt actually has (`010`, `011`, `012`, `015`, then eight digits).
/// Egypt is the only market the app serves (spec v3.1), so anything else - a
/// foreign national number, a landline, a string of eleven digits that is not a
/// mobile - is not a number this screen can reach, and wa.me would take it and
/// answer "phone number shared via url is invalid" at the other end.
///
/// A number that does carry a country code is trusted as it is, with one
/// exception: a `+20` number still has to be an Egyptian mobile once the code
/// is off it. A branch phone can be a landline (`+20 2 ...` in Cairo, `+20 3
/// ...` in Giza), and a landline has no WhatsApp chat to open: the control is
/// hidden rather than opening a chat nobody reads. Other country codes are left
/// alone, because this app cannot know their numbering plans.
///
/// Null when there is no number to open. The screens draw no WhatsApp control
/// then, the same rule the call button follows.
Uri? riderWhatsAppLink(String? phone, {String countryCode = _egypt}) {
  var raw = (phone ?? '').trim();
  if (raw.isEmpty) return null;
  // "01012345678 ext 42", "x42", "#42": everything from the marker on is a
  // desk extension, not the number, and gluing it on dials a stranger.
  raw = raw.split(_extension).first;
  // "+20 (0)10 1234 5678" writes the trunk zero in brackets after the country
  // code. It is not part of the number, and keeping it makes 2001012345678.
  raw = raw.replaceAll(_bracketedZero, '');
  var digits = raw.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return null;
  // `+20...` and `0020...` are both already international; only a number with
  // neither a plus nor a 00 prefix is read as national.
  final carriesCountryCode = raw.startsWith('+') || digits.startsWith('00');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (countryCode == _egypt && digits.startsWith(_egypt)) {
    // "+20 010 1234 5678" keeps the trunk zero after the country code, which
    // WhatsApp tolerates and which is the same number: drop it before the
    // mobile check rather than hiding a number that used to open the chat.
    var national = digits.substring(_egypt.length);
    if (national.startsWith('0')) national = national.substring(1);
    if (!_egyptianMobile.hasMatch(national)) return null;
    // The link carries the canonical form, so the chat opens the same number
    // however it was typed.
    digits = '$_egypt$national';
  } else if (!carriesCountryCode) {
    final national = digits.startsWith('0') ? digits.substring(1) : digits;
    if (!_egyptianMobile.hasMatch(national)) return null;
    digits = '$countryCode$national';
  }
  // E.164 holds at most 15 digits, and nothing shorter than 10 is a phone this
  // screen could reach.
  if (digits.length < 10 || digits.length > 15) return null;
  return Uri.https('wa.me', '/$digits');
}

const _egypt = '20';

/// An Egyptian mobile without its trunk zero: one of the four mobile prefixes
/// and eight digits. 010, 011, 012 and 015 are the prefixes the networks issue.
final _egyptianMobile = RegExp('^(10|11|12|15)[0-9]{8}\$');

/// Where a typed number stops being a number: an extension marker and whatever
/// follows it.
final _extension = RegExp(
  r'\s*(?:ext\.?|extension|x|#)\s*[0-9]*',
  caseSensitive: false,
);

/// A trunk zero written in brackets after a country code, as some forms print
/// it: `+20 (0)10 ...`.
final _bracketedZero = RegExp(r'\(\s*0\s*\)');
