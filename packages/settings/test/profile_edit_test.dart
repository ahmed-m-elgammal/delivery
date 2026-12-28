import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settings/settings.dart';
import 'package:settings/settings_testing.dart';

Widget app({
  required Widget home,
  Locale locale = const Locale('en'),
  GlobalKey<NavigatorState>? navigatorKey,
}) => MaterialApp(
  navigatorKey: navigatorKey,
  locale: locale,
  localizationsDelegates: const [
    ...SettingsLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: SettingsLocalizations.supportedLocales,
  home: home,
);

/// Pumps a host screen that opens the editor, and answers with the route's
/// result once the editor closes.
Future<bool? Function()> openEditor(
  WidgetTester tester,
  InMemorySettingsRepository repository,
) async {
  bool? result;
  await tester.pumpWidget(
    app(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => ProfileEditScreen(repository: repository),
                  ),
                );
              },
              child: const Text('open editor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open editor'));
  await tester.pumpAndSettle();
  return () => result;
}

void main() {
  test('the editor starts from what the customer already saved', () async {
    final vm = ProfileEditViewModel(repository: InMemorySettingsRepository());
    await vm.load();
    expect(vm.name, 'Ahmed Hassan');
    expect(vm.phone, '+20 100 123 4567');
    expect(vm.canSave, isTrue);
  });

  test('an empty field blocks the save and names itself', () async {
    final vm = ProfileEditViewModel(repository: InMemorySettingsRepository());
    await vm.load();
    vm.setName('   ');
    expect(vm.canSave, isFalse);
    expect(vm.block, ProfileEditBlock.name);
    vm.setName('Ali');
    vm.setPhone('');
    expect(vm.canSave, isFalse);
    expect(vm.block, ProfileEditBlock.phone);
  });

  test('saving writes both fields through the repository', () async {
    final repository = InMemorySettingsRepository();
    final vm = ProfileEditViewModel(repository: repository);
    await vm.load();
    vm.setName('  Ali Max ');
    vm.setPhone(' +201025846123 ');
    await vm.save();
    expect(vm.saved, isTrue);
    final saved = await repository.fetchProfile();
    expect(saved.name, 'Ali Max');
    expect(saved.phone, '+201025846123');
  });

  test('a refused save keeps the server code and does not close', () async {
    final repository = InMemorySettingsRepository()
      ..saveFailureCode = 'save_profile:invalid_phone';
    final vm = ProfileEditViewModel(repository: repository);
    await vm.load();
    await vm.save();
    expect(vm.saved, isFalse);
    expect(vm.failureCode, 'save_profile:invalid_phone');
    expect((await repository.fetchProfile()).phone, '+20 100 123 4567');
  });

  test('a load that fails offers the retry instead of empty fields', () async {
    final vm = ProfileEditViewModel(
      repository: InMemorySettingsRepository(failActions: true),
    );
    await vm.load();
    expect(vm.failed, isTrue);
    expect(vm.loading, isFalse);
  });

  testWidgets('the editor shows the saved values and pops true on save', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository();
    final result = await openEditor(tester, repository);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Ahmed Hassan'), findsOneWidget);
    expect(find.text('+20 100 123 4567'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Ali Max');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(result(), isTrue);
    expect((await repository.fetchProfile()).name, 'Ali Max');
  });

  testWidgets('an empty name says why the save is disabled', (tester) async {
    final repository = InMemorySettingsRepository();
    final result = await openEditor(tester, repository);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    expect(find.text('Enter your name.'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result(), isNull);
    expect((await repository.fetchProfile()).name, 'Ahmed Hassan');
  });

  testWidgets('a refused phone is shown as a phone line', (tester) async {
    final repository = InMemorySettingsRepository()
      ..saveFailureCode = 'save_profile:invalid_phone';
    final result = await openEditor(tester, repository);
    await tester.enterText(find.byType(TextField).last, '123');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a mobile number we can reach you on.'),
      findsOneWidget,
    );
    expect(result(), isNull);
  });

  testWidgets('the Arabic editor speaks Arabic', (tester) async {
    await tester.pumpWidget(
      app(
        locale: const Locale('ar'),
        home: ProfileEditScreen(repository: InMemorySettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('عدّل بياناتك'), findsOneWidget);
    expect(find.text('رقم الموبايل'), findsOneWidget);
    expect(find.text('احفظ'), findsOneWidget);
  });

  testWidgets('the Profile tab opens the editor and shows the new name', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      app(
        navigatorKey: navigator,
        home: SettingsScreen(
          repository: repository,
          embedded: true,
          onLanguageChanged: (_) {},
          onSignedOut: () {},
          onAccountDeleted: () {},
          onEditProfile: () => navigator.currentState!.push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => ProfileEditScreen(repository: repository),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ahmed Hassan'), findsOneWidget);

    await tester.tap(find.text('Edit name and mobile number'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Ali Max');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Ali Max'), findsOneWidget);
    expect(find.text('Ahmed Hassan'), findsNothing);
  });

  testWidgets('no editor row without the callback or for a guest', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        home: SettingsScreen(
          repository: InMemorySettingsRepository(),
          onLanguageChanged: (_) {},
          onSignedOut: () {},
          onAccountDeleted: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit name and mobile number'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      app(
        home: SettingsScreen(
          repository: InMemorySettingsRepository(guest: true),
          onLanguageChanged: (_) {},
          onSignedOut: () {},
          onAccountDeleted: () {},
          onEditProfile: () async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit name and mobile number'), findsNothing);
  });

  test('an Arabic-Indic number is saved as the digits the backend stores', () async {
    // save_profile keeps ASCII digits only (0039:145-149), so this screen used
    // to refuse a number typed on an Arabic keypad with nothing naming why
    final repository = InMemorySettingsRepository();
    final vm = ProfileEditViewModel(repository: repository);
    await vm.load();
    vm.setPhone('٠١٠٠٠٠٠٠٠٠١');
    await vm.save();

    expect(vm.saved, isTrue);
    expect((await repository.fetchProfile()).phone, '01000000001');
  });
}
