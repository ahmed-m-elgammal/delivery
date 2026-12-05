import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';

import 'package:mobile/features/rider/rider_account_wiring.dart';

void main() {
  test('the choice is written, then the app locale follows', () async {
    final settings = InMemorySettingsRepository();
    final locale = ValueNotifier<Locale?>(null);
    await riderLanguageSelected(settings, locale)('ar');
    expect(locale.value, const Locale('ar'));
    expect((await settings.fetchSettings()).languageCode, 'ar');
  });

  test('a failed write leaves the app locale alone', () async {
    final settings = InMemorySettingsRepository(failActions: true);
    final locale = ValueNotifier<Locale?>(const Locale('en'));
    await expectLater(
      riderLanguageSelected(settings, locale)('ar'),
      throwsStateError,
    );
    expect(locale.value, const Locale('en'));
  });
}
