import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';

Widget app(
  InMemorySettingsRepository repo, {
  void Function(String)? onLanguage,
  VoidCallback? onSignedOut,
  VoidCallback? onDeleted,
  VoidCallback? onSignIn,
  VoidCallback? onTerms,
  VoidCallback? onPrivacy,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    ...SettingsLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: SettingsLocalizations.supportedLocales,
  home: SettingsScreen(
    repository: repo,
    onLanguageChanged: onLanguage ?? (_) {},
    onSignedOut: onSignedOut ?? () {},
    onAccountDeleted: onDeleted ?? () {},
    onSignIn: onSignIn,
    onOpenTerms: onTerms,
    onOpenPrivacy: onPrivacy,
  ),
);

void main() {
  testWidgets('shows the account and has no theme row', (tester) async {
    await tester.pumpWidget(app(InMemorySettingsRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Ahmed Hassan'), findsOneWidget);
    expect(find.text('+20 100 123 4567'), findsOneWidget);
    expect(find.textContaining('Theme'), findsNothing);
    expect(find.textContaining('Dark'), findsNothing);
  });

  testWidgets('picking Arabic saves it and tells the app', (tester) async {
    final repo = InMemorySettingsRepository();
    String? applied;
    await tester.pumpWidget(app(repo, onLanguage: (c) => applied = c));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(applied, 'ar');
    expect((await repo.fetchSettings()).languageCode, 'ar');
  });

  testWidgets('the checkmark follows the language on screen', (tester) async {
    // nothing was ever saved, so the app follows the phone: English. The
    // repository's default (Arabic) must not put the checkmark on a row the
    // screen is not speaking.
    final repo = InMemorySettingsRepository(languageCode: 'ar');
    await tester.pumpWidget(app(repo, locale: const Locale('en')));
    await tester.pumpAndSettle();
    final check = tester.getCenter(find.byIcon(Icons.check_rounded));
    final english = tester.getCenter(find.text('English'));
    final arabic = tester.getCenter(find.text('العربية'));
    expect(
      (check.dy - english.dy).abs() < (check.dy - arabic.dy).abs(),
      isTrue,
      reason: 'the check sits on the row the screen is speaking',
    );
  });

  testWidgets('a row that already looks selected still applies on tap', (
    tester,
  ) async {
    // the saved value says Arabic and the app is rendering English: tapping
    // Arabic must switch the app, not return silently because the saved value
    // already equals it
    final repo = InMemorySettingsRepository(languageCode: 'ar');
    String? applied;
    await tester.pumpWidget(app(repo, onLanguage: (c) => applied = c));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(applied, 'ar');
  });

  testWidgets('the notifications switch persists', (tester) async {
    final repo = InMemorySettingsRepository();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect((await repo.fetchSettings()).notificationsEnabled, isFalse);
  });

  testWidgets('order updates turn on when the phone grants them', (
    tester,
  ) async {
    final repo = InMemorySettingsRepository(notificationsEnabled: false);
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect((await repo.fetchSettings()).notificationsEnabled, isTrue);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('a refused permission leaves the switch off and says where', (
    tester,
  ) async {
    final repo = InMemorySettingsRepository(
      notificationsEnabled: false,
      notificationsGranted: false,
    );
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect((await repo.fetchSettings()).notificationsEnabled, isFalse);
    expect(
      find.text(
        "Notifications are off for Marketak in your phone's settings. "
        'Allow them there and they will arrive.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sign out asks first, then signs out', (tester) async {
    final repo = InMemorySettingsRepository();
    var signedOut = false;
    await tester.pumpWidget(app(repo, onSignedOut: () => signedOut = true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.signOutCount, 0);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Sign out'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.signOutCount, 1);
    expect(signedOut, isTrue);
  });

  testWidgets('delete account needs the confirm dialog', (tester) async {
    final repo = InMemorySettingsRepository();
    var deleted = false;
    await tester.pumpWidget(app(repo, onDeleted: () => deleted = true));
    await tester.pumpAndSettle();
    // delete account is its own group at the very bottom of the screen now
    await tester.scrollUntilVisible(find.text('Delete account'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(repo.deleteCount, 0);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete account'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.deleteCount, 1);
    expect(deleted, isTrue);
  });

  testWidgets('a delete the server refuses keeps the screen and the session', (
    tester,
  ) async {
    // The phone only clears its local state (cart, session, navigation) after
    // the server says the login is gone. A refusal - an order still on the way,
    // a login delete that failed - must leave the customer where they are, with
    // an error they can retry, not signed out of an account that still exists.
    final repo = InMemorySettingsRepository();
    var deleted = false;
    await tester.pumpWidget(app(repo, onDeleted: () => deleted = true));
    await tester.pumpAndSettle();
    repo.failActions = true;
    await tester.scrollUntilVisible(find.text('Delete account'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete account'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('That did not go through. Try again.'), findsOneWidget);
    expect(deleted, isFalse);
    expect(repo.signOutCount, 0);
  });

  testWidgets('a failed write shows the error and does not navigate', (
    tester,
  ) async {
    final repo = InMemorySettingsRepository();
    var signedOut = false;
    await tester.pumpWidget(app(repo, onSignedOut: () => signedOut = true));
    await tester.pumpAndSettle();
    repo.failActions = true;
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Sign out'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('That did not go through. Try again.'), findsOneWidget);
    expect(signedOut, isFalse);
  });

  testWidgets('a guest has no sign out or delete row', (tester) async {
    await tester.pumpWidget(app(InMemorySettingsRepository(guest: true)));
    await tester.pumpAndSettle();
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Sign out'), findsNothing);
    expect(find.text('Delete account'), findsNothing);
    // no onSignIn callback: the Sign in action is hidden too
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('a guest can sign in from the account row', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      app(
        InMemorySettingsRepository(guest: true),
        onSignIn: () => opened = true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    expect(opened, isTrue);
  });

  testWidgets('the delete confirm button is red, Cancel is not', (
    tester,
  ) async {
    await tester.pumpWidget(app(InMemorySettingsRepository()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Delete account'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    Color? colorOf(String label) {
      final button = tester.widget<TextButton>(
        find.ancestor(
          of: find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(label),
          ),
          matching: find.byType(TextButton),
        ),
      );
      return button.style?.foregroundColor?.resolve({});
    }

    expect(colorOf('Delete account'), AppColors.error);
    expect(colorOf('Cancel'), isNull);
  });

  testWidgets('Terms and Privacy are on the screen and open the documents', (
    tester,
  ) async {
    var terms = 0;
    var privacy = 0;
    await tester.pumpWidget(
      app(
        InMemorySettingsRepository(),
        onTerms: () => terms++,
        onPrivacy: () => privacy++,
      ),
    );
    await tester.pumpAndSettle();
    // the two documents are small footer links now, not a card of their own,
    // and the footer sits under the delete-account group at the bottom of the
    // screen: a person scrolls to it
    expect(find.text('Legal'), findsNothing);
    await tester.scrollUntilVisible(find.text('Terms of Service'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Terms of Service'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    await tester.tap(find.text('Terms of Service'));
    await tester.pumpAndSettle();
    expect(terms, 1);
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(privacy, 1);
  });

  testWidgets('a guest finds them too, in Arabic as well as English', (
    tester,
  ) async {
    // the policy is about the app, not the account: a guest who cannot sign
    // out still has to be able to read it, and the same rows carry the Arabic
    await tester.pumpWidget(
      app(
        InMemorySettingsRepository(guest: true),
        onTerms: () {},
        onPrivacy: () {},
        locale: const Locale('ar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('شروط الخدمة'), findsOneWidget);
    expect(find.text('سياسة الخصوصية'), findsOneWidget);
  });

  testWidgets('no legal rows without the callbacks that open them', (
    tester,
  ) async {
    await tester.pumpWidget(app(InMemorySettingsRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Terms of Service'), findsNothing);
    expect(find.text('Privacy Policy'), findsNothing);
  });
}
