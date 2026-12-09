import 'package:flutter_test/flutter_test.dart';
import 'package:help/help.dart';

/// The support links behind the order screens' Call and WhatsApp controls
/// (rules-v1 6.2). Pure functions: the composition root opens the uri.
void main() {
  test('no number means no links and no controls', () {
    const none = SupportContacts.none();
    expect(none.isConfigured, isFalse);
    expect(none.callLink, isNull);
    expect(none.whatsappLink('Hi'), isNull);

    const blank = SupportContacts('  ');
    expect(blank.isConfigured, isFalse);
    expect(blank.callLink, isNull);
  });

  test('call dials the international number', () {
    expect(
      const SupportContacts('+201025846123').callLink.toString(),
      'tel:+201025846123',
    );
    // the same number without the plus dials the same place
    expect(
      const SupportContacts('201025846123').callLink.toString(),
      'tel:+201025846123',
    );
  });

  test('WhatsApp opens Ali with the order number in the message', () {
    final uri = const SupportContacts('+201025846123').whatsappLink(
      'Hi, I need help with order #1042',
    );
    expect(uri!.host, 'wa.me');
    expect(uri.path, '/201025846123');
    expect(uri.queryParameters['text'], 'Hi, I need help with order #1042');
  });

  test('an empty message leaves a bare WhatsApp link', () {
    final uri = const SupportContacts('+201025846123').whatsappLink('  ');
    expect(uri.toString(), 'https://wa.me/201025846123');
  });

  test('a number typed with spaces still works', () {
    const typed = SupportContacts('+20 102 584 6123');
    expect(typed.callLink.toString(), 'tel:+201025846123');
    expect(typed.whatsappLink('').toString(), 'https://wa.me/201025846123');
  });
}
