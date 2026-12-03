import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/home/home_screen.dart';
import 'package:mobile/features/splash/splash_screen.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('app opens on the splash and reaches home', (tester) async {
    await tester.pumpWidget(const MarketakApp(locale: Locale('en')));
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);

    // splash hold is 2.2s; the Lottie animation never settles, so
    // advance fake time instead of pumpAndSettle
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Welcome to Marketak'), findsOneWidget);
  });

  testWidgets('app renders Arabic in an RTL direction', (tester) async {
    await tester.pumpWidget(const MarketakApp(locale: Locale('ar')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('أهلاً بك في ماركتك'), findsOneWidget);
    final context = tester.element(find.text('أهلاً بك في ماركتك'));
    expect(Directionality.of(context), TextDirection.rtl);
  });
}
