import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:profile/profile.dart';
import 'package:profile/profile_testing.dart';

Widget app(AddressRepository repo, {Locale locale = const Locale('en')}) =>
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...ProfileLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: ProfileLocalizations.supportedLocales,
      home: SavedAddressesScreen(repository: repo),
    );

void main() {
  test('view model loads, switches the default and removes', () async {
    final vm = SavedAddressesViewModel(repository: InMemoryAddressRepository());
    await vm.load();
    expect(vm.addresses!.first.id, 'a1');
    await vm.makeDefault('a2');
    expect(vm.addresses!.first.id, 'a2');
    expect(vm.addresses!.where((a) => a.isDefault), hasLength(1));
    await vm.remove('a2');
    expect(vm.addresses!.map((a) => a.id), ['a1']);
    expect(vm.addresses!.single.isDefault, isTrue);
  });

  test('a failed write is flagged once and keeps the list', () async {
    final repo = InMemoryAddressRepository();
    final vm = SavedAddressesViewModel(repository: repo);
    await vm.load();
    repo.fail = true;
    await vm.remove('a1');
    expect(vm.actionFailed, isTrue);
    vm.clearActionFailed();
    expect(vm.actionFailed, isFalse);
    expect(vm.addresses, hasLength(2));
  });

  test('a failed load shows the error state', () async {
    final vm = SavedAddressesViewModel(
      repository: InMemoryAddressRepository(fail: true),
    );
    await vm.load();
    expect(vm.failed, isTrue);
  });

  testWidgets('lists addresses, marks the default, deletes after asking', (
    tester,
  ) async {
    final repo = InMemoryAddressRepository();
    await tester.pumpWidget(app(repo));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    await tester.tap(find.text('Use for orders'));
    await tester.pumpAndSettle();
    expect((await repo.fetch()).first.id, 'a2');
    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete this address?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(await repo.fetch(), hasLength(1));
  });

  testWidgets('no addresses shows the empty state', (tester) async {
    await tester.pumpWidget(app(InMemoryAddressRepository(addresses: [])));
    await tester.pumpAndSettle();
    expect(find.text('No saved addresses yet'), findsOneWidget);
  });
}
