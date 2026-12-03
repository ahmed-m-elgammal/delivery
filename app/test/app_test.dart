import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('app renders English', (tester) async {
    await tester.pumpWidget(const MarketakApp(locale: Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('Marketak'), findsWidgets);
    expect(find.text('Welcome to Marketak'), findsOneWidget);
  });

  testWidgets('app renders Arabic in an RTL direction', (tester) async {
    await tester.pumpWidget(const MarketakApp(locale: Locale('ar')));
    await tester.pumpAndSettle();
    expect(find.text('ماركتك'), findsWidgets);
    expect(find.text('أهلاً بك في ماركتك'), findsOneWidget);
    final context = tester.element(find.text('أهلاً بك في ماركتك'));
    expect(Directionality.of(context), TextDirection.rtl);
  });
}
