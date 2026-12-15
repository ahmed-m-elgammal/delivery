/// The WhatsApp link for a phone number, in the international form `wa.me`
/// needs.
///
/// The numbers on a rider card arrive as they were typed: the customer's at
/// checkout (`orders.address_phone`, which 0156 only checks for digits) and the
/// vendor's on its branch. Neither is guaranteed to carry a country code, and
/// `01012345678` and `+201012345678` are the same phone. `wa.me` wants digits
/// only, country code first, no plus and no trunk zero, so a national number is
/// turned into the international one here. Egypt is the only market the app
/// serves (spec v3.1), so a national number is read as Egyptian; a number that
/// already carries a country code is left as it is.
///
/// Null when there is no number to open - blank, or too short to be a phone
/// once the punctuation is gone. The screens draw no WhatsApp control then,
/// the same rule the call button follows.
Uri? riderWhatsAppLink(String? phone, {String countryCode = _egypt}) {
  final raw = (phone ?? '').trim();
  if (raw.isEmpty) return null;
  var digits = raw.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return null;
  // `+20...` and `0020...` are both already international; only a number with
  // neither a plus nor a 00 prefix is read as national.
  final carriesCountryCode = raw.startsWith('+') || digits.startsWith('00');
  if (digits.startsWith('00')) {
    digits = digits.substring(2);
  } else if (!carriesCountryCode && digits.startsWith('0')) {
    digits = '$countryCode${digits.substring(1)}';
  } else if (!carriesCountryCode &&
      digits.length == 10 &&
      digits.startsWith('1')) {
    // the mobile number with its trunk zero already dropped
    digits = '$countryCode$digits';
  }
  // E.164 holds at most 15 digits, and nothing shorter than 10 is a phone this
  // screen could reach: wa.me answers "phone number shared via url is invalid"
  // for both, which is a dead button with extra steps.
  if (digits.length < 10 || digits.length > 15) return null;
  return Uri.https('wa.me', '/$digits');
}

const _egypt = '20';
