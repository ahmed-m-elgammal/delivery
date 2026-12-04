import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/home_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(String address) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    body: HomeHeader(address: address, cartItemCount: 0),
  ),
);

void main() {
  testWidgets('a known address shows under Deliver to', (tester) async {
    await tester.pumpWidget(_host('12 Main St'));
    expect(find.text('Deliver to'), findsOneWidget);
    expect(find.text('12 Main St'), findsOneWidget);
  });

  testWidgets('no address hides the Deliver to block', (tester) async {
    await tester.pumpWidget(_host(''));
    expect(find.text('Deliver to'), findsNothing);
  });
}
