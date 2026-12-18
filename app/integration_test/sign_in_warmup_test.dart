// Warms the Simulator up: launches the real app, leaves it on the sign-in
// screen long enough to be filmed, then signs the seeded test customer in
// through Supabase so the session is on the device for the next run.
//
// This is not a product sign-in path. Nothing in the app is added or changed:
// the test talks to the same client the app already started, and the session it
// leaves behind is exactly the session a Google round trip would have left.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mobile/main.dart' as app;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/flow_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('leave a signed-in session on this device', (tester) async {
    const email = String.fromEnvironment('E2E_CUSTOMER_EMAIL');
    const password = String.fromEnvironment('E2E_CUSTOMER_PASSWORD');
    expect(email, isNotEmpty, reason: 'the job passes the seeded customer');
    expect(password, isNotEmpty, reason: 'the job passes the seeded password');

    app.main();
    // the login screen is what the first clip films: give it a few seconds
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    say('sign-in screen up: ${visibleText(tester)}');

    await Supabase.instance.client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final session = Supabase.instance.client.auth.currentSession;
    expect(session, isNotNull, reason: 'the password grant must leave a session');
    say('signed in as ${session!.user.email}');
    // let the client persist the session before the process ends
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  });
}
