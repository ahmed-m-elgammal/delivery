import 'package:help/help.dart';
import 'package:orders/orders.dart';

/// The support number the order screens offer (rules-v1 6.2), read once at
/// start from the dashboard setting `help_whatsapp_number`.
///
/// The setting is Ali's own number, and it is configuration: nothing is
/// hardcoded in a screen, so changing it on the dashboard changes the Call and
/// WhatsApp controls without a release. A missing or unreadable setting means
/// no number at all, and the order screens then draw no support control rather
/// than one that does nothing.
Future<SupportContacts> readSupportContacts(
  SupabaseOrdersGateway gateway,
) async {
  try {
    final settings = await gateway.publicSettings(['help_whatsapp_number']);
    final value = settings['help_whatsapp_number'];
    return value is String ? SupportContacts(value) : const SupportContacts.none();
  } on Exception {
    // the order screens still work, they just offer no support line
    return const SupportContacts.none();
  }
}
