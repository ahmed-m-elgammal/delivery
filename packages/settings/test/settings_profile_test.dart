import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';

Widget app({
  required InMemorySettingsRepository repo,
  VoidCallback? onOrderHistory,
  bool embedded = true,
}) => MaterialApp(
  localizationsDelegates: const [
    ...SettingsLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: SettingsLocalizations.supportedLocales,
  home: SettingsScreen(
    repository: repo,
    onLanguageChanged: (_) {},
    onSignedOut: () {},
    onAccountDeleted: () {},
    onOrderHistory: onOrderHistory,
    embedded: embedded,
  ),
);

void main() {
  testWidgets('the Profile tab shows Order history and opens it', (t) async {
    var opened = 0;
    await t.pumpWidget(
      app(repo: InMemorySettingsRepository(), onOrderHistory: () => opened++),
    );
    await t.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    await t.tap(find.text('Order history'));
    expect(opened, 1);
  });

  testWidgets('no Order history row without a callback or for a guest', (
    t,
  ) async {
    await t.pumpWidget(app(repo: InMemorySettingsRepository()));
    await t.pumpAndSettle();
    expect(find.text('Order history'), findsNothing);

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      app(
        repo: InMemorySettingsRepository(guest: true),
        onOrderHistory: () {},
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Order history'), findsNothing);
  });

  testWidgets('a screen that is not the tab keeps the Settings title', (
    t,
  ) async {
    await t.pumpWidget(
      app(repo: InMemorySettingsRepository(), embedded: false),
    );
    await t.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
  });
}
