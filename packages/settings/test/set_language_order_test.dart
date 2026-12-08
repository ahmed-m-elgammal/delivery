import 'package:flutter_test/flutter_test.dart';
import 'package:settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// setLanguage writes the device preference first: it is what the app reads at
/// launch. With no signed-in user there is no profile write at all, so this
/// proves the device half and that the call does not depend on the network.
/// The "profile write fails" half needs a signed-in client; see the report.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the device preference holds the choice with no session', () async {
    final repo = SupabaseSettingsRepository(
      SupabaseClient('http://localhost:1', 'anon-key'),
    );
    await repo.setLanguage('en');
    expect(await SupabaseSettingsRepository.savedLanguage(), 'en');
    await repo.setLanguage('ar');
    expect(await SupabaseSettingsRepository.savedLanguage(), 'ar');
  });
}
