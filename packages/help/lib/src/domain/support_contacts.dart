import 'package:flutter/foundation.dart';

/// The support line the order screens offer (rules-v1 6.2): Ali's own
/// number, by phone call or WhatsApp, with the order number already in the
/// message.
///
/// The number is a dashboard setting (`help_whatsapp_number`, 0010 and 0049),
/// never a literal in a screen. The setting's own hint asks for the country
/// code, digits only, so the links are built from the digits it holds: a
/// number saved as `+201025846123` and one saved as `201025846123` reach the
/// same place.
///
/// A build with no number configured draws no support control at all, rather
/// than a button that does nothing when a customer taps it with a problem.
class SupportContacts {
  const SupportContacts(this.number);

  /// Nothing configured: every link is null.
  const SupportContacts.none() : number = null;

  /// The number as the setting holds it, or null when it is empty.
  final String? number;

  /// Digits only, or null when the setting holds no number at all.
  String? get _digits {
    final digits = (number ?? '').replaceAll(RegExp('[^0-9]'), '');
    return digits.isEmpty ? null : digits;
  }

  /// True when a customer has a number to reach, so the controls can show.
  bool get isConfigured => _digits != null;

  /// The `tel:` link behind Call, or null when there is no number. The `+`
  /// makes the dialler read the digits as an international number instead of
  /// a local one.
  Uri? get callLink {
    final digits = _digits;
    if (digits == null) return null;
    return Uri.parse('tel:+$digits');
  }

  /// The `https://wa.me/` link behind WhatsApp with [message] prefilled, or
  /// null when there is no number. The web link opens the app when it is
  /// installed and the browser when it is not.
  Uri? whatsappLink(String message) {
    final digits = _digits;
    if (digits == null) return null;
    final text = message.trim();
    return Uri.https('wa.me', '/$digits', text.isEmpty ? null : {'text': text});
  }
}

/// The two button actions a screen binds to its Call and WhatsApp controls.
///
/// A null action means the control is not drawn at all, which is what a
/// missing number and a phone with nothing to open a link must both look
/// like: a customer with a problem should never tap a button that does
/// nothing.
typedef SupportActions = ({VoidCallback? call, VoidCallback? whatsApp});

/// Binds [contacts] to the app's one link launcher (the composition root owns
/// it, the feature packages hold no platform call).
SupportActions supportActions({
  required SupportContacts contacts,
  required String message,
  required void Function(Uri link)? open,
}) {
  VoidCallback? bind(Uri? link) {
    if (open == null || link == null) return null;
    return () => open(link);
  }

  return (
    call: bind(contacts.callLink),
    whatsApp: bind(contacts.whatsappLink(message)),
  );
}
