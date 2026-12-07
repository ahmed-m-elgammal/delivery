import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'fake_account.dart';

/// Pumps [home] under the brand theme in [locale]. [scale] is the text scale.
Future<void> pumpRider(
  WidgetTester t,
  Widget home, {
  Locale locale = const Locale('en'),
  double scale = 1.0,
  bool banner = true,
  double width = 390,
  double height = 844,
}) async {
  // Logical size, so a frame can be pinned to a narrow phone (320) without
  // changing the pixels-per-point of the goldens.
  t.view.physicalSize = Size(width * 3, height * 3);
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: banner,
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...RiderLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: RiderLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: home,
    ),
  );
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

/// The orders home with the account screens, on scripted fakes.
Widget riderHome(
  FakeAccount account,
  RiderOrdersRepository orders, {
  void Function()? onSignOut,
  void Function(String phone)? onCall,
}) => RiderHomeScreen(
  orders: orders,
  onSignOut: onSignOut ?? () {},
  services: servicesFor(account, onCall: onCall),
);

RiderLocalizations l10nOf(WidgetTester t, Type screen) =>
    RiderLocalizations.of(t.element(find.byType(screen).first));
