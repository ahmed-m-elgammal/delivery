import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'fake_account.dart';
import 'fake_shift.dart';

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
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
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
  FakeShifts? shifts,
  void Function()? onSignOut,
  void Function(String phone)? onCall,
  RiderStatementRepository? statements,
}) => RiderHomeScreen(
  orders: orders,
  onSignOut: onSignOut ?? () {},
  services: servicesFor(account, shifts: shifts, onCall: onCall),
  statements: statements,
);

RiderLocalizations l10nOf(WidgetTester t, Type screen) =>
    RiderLocalizations.of(t.element(find.byType(screen).first));

/// ci.yml counts one of these lines per rendered frame, so a group that skips
/// (the dart-define not reaching the test process) cannot pass as a green run.
/// The pixel comparison is still what catches a changed frame: this line only
/// says the frame was rendered.
void frameRan(String name) {
  // ignore: avoid_print
  print('\u2705 $name');
}
