import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:catalog/catalog.dart';
import 'package:mobile/features/splash/splash_screen.dart';
import 'package:mobile/main.dart';

void main() {
  testWidgets('app flows splash, login, then home as guest', (tester) async {
    await tester.pumpWidget(const MarketakApp(locale: Locale('en')));
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);

    // splash hold is 2.2s; the Lottie animation never settles, so
    // advance fake time instead of pumpAndSettle
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.tap(find.text('Explore as guest'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));

    // the catalog home loads its fixtures after AppDuration.medium
    await tester.pump(AppDuration.medium);
    await tester.pump();

    expect(find.byType(HomeScreen), findsOneWidget);
    // vendors sit below the fold of the 800x600 test surface, so
    // assert the active-order card near the top instead
    expect(find.text('Order #1042 · Preparing'), findsOneWidget);
  });

  testWidgets('app renders the Arabic login in an RTL direction', (
    tester,
  ) async {
    await tester.pumpWidget(const MarketakApp(locale: Locale('ar')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('تصفح كزائر'), findsOneWidget);
    final context = tester.element(find.text('تصفح كزائر'));
    expect(Directionality.of(context), TextDirection.rtl);
  });
}
