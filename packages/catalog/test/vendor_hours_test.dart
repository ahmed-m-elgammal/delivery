import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The hours block on the vendor page: the week grouped into lines, a window
/// that runs past midnight, and a holiday named when one is running. Both
/// languages, because the block mixes day names, numbers and clock markers.
Widget _host({
  required List<OpeningWindow> hours,
  BranchClosure? closure,
  String? branchName,
  String locale = 'en',
}) => MaterialApp(
  locale: Locale(locale),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    body: VendorHoursBlock(
      hours: hours,
      closure: closure,
      branchName: branchName,
    ),
  ),
);

void main() {
  testWidgets('a week of the same hours reads as one line', (tester) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 2, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 5, opens: '14:00', closes: '23:00'),
        ],
      ),
    );
    expect(find.text('Opening hours'), findsOneWidget);
    expect(find.text('Sunday - Thursday: 9:00 AM - 11:00 PM'), findsOneWidget);
    expect(find.text('Friday: 2:00 PM - 11:00 PM'), findsOneWidget);
  });

  testWidgets('a window past midnight says so', (tester) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 1, opens: '20:00', closes: '02:00'),
        ],
      ),
    );
    expect(find.text('Monday: 8:00 PM - 2:00 AM (next day)'), findsOneWidget);
  });

  testWidgets('a running holiday is named, with its reason', (tester) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
        ],
        closure: BranchClosure(
          endsLocal: DateTime(2026, 12, 12, 18, 30),
          reasonEn: 'Holiday',
          reasonAr: 'عيد',
        ),
      ),
    );
    expect(find.text('Closed today until 6:30 PM'), findsOneWidget);
    expect(find.text('Reason: Holiday'), findsOneWidget);
  });

  testWidgets('in Arabic the days, the markers and the reason are Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        locale: 'ar',
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
        ],
        closure: BranchClosure(
          endsLocal: DateTime(2026, 12, 12, 18, 30),
          reasonEn: 'Holiday',
          reasonAr: 'عيد',
        ),
      ),
    );
    expect(find.text('ساعات العمل'), findsOneWidget);
    expect(find.text('الأحد - الاثنين: 9:00 ص - 11:00 م'), findsOneWidget);
    expect(find.text('مغلق النهارده لحد 6:30 م'), findsOneWidget);
    expect(find.text('السبب: عيد'), findsOneWidget);
  });

  testWidgets('a closure that ends tomorrow says tomorrow, not today', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
        ],
        closure: BranchClosure(
          endsLocal: DateTime(2026, 12, 13, 9, 0),
          dayOffset: 1,
          reasonEn: 'Holiday',
          reasonAr: 'عيد',
        ),
      ),
    );
    expect(find.text('Closed until tomorrow 9:00 AM'), findsOneWidget);
    expect(find.text('Closed today until 9:00 AM'), findsNothing);
  });

  testWidgets('a closure that ends on a later day names the day', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
        ],
        closure: BranchClosure(
          // a Friday, three days out
          endsLocal: DateTime(2026, 12, 18, 14, 0),
          dayOffset: 3,
          reasonEn: 'Holiday',
          reasonAr: 'عيد',
        ),
      ),
    );
    expect(find.text('Closed until Friday 2:00 PM'), findsOneWidget);
  });

  testWidgets('a closed day is named rather than implied open', (tester) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 2, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
          OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
        ],
      ),
    );
    expect(find.text('Closed: Friday'), findsOneWidget);
  });

  testWidgets('a vendor with more than one branch names the branch', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
        ],
        branchName: 'El Salam branch',
      ),
    );
    expect(find.text('Opening hours · El Salam branch'), findsOneWidget);
  });

  testWidgets('no hours and no holiday draws nothing at all', (tester) async {
    await tester.pumpWidget(_host(hours: const []));
    expect(find.text('Opening hours'), findsNothing);
  });

  testWidgets('a branch open around the clock reads as 24 hours', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 0, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 1, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 2, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 3, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 4, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 5, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 6, opens: '00:00', closes: '00:00'),
        ],
      ),
    );
    expect(find.text('Saturday - Friday: 24 hours'), findsOneWidget);
    // the string every seeded branch used to print
    expect(find.textContaining('12:00 AM - 12:00 AM'), findsNothing);
  });

  testWidgets('an overnight window shows on the day it runs into', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        hours: const [
          OpeningWindow(weekday: 6, opens: '20:00', closes: '02:00'),
        ],
      ),
    );
    expect(find.text('Saturday: 8:00 PM - 2:00 AM (next day)'), findsOneWidget);
    expect(find.text('Sunday: 12:00 AM - 2:00 AM'), findsOneWidget);
    // Sunday is open in its first two hours, so it is not a closed day
    expect(
      find.text('Closed: Monday, Tuesday, Wednesday, Thursday, Friday'),
      findsOneWidget,
    );
  });

  testWidgets('the all-day line is Arabic in Arabic', (tester) async {
    await tester.pumpWidget(
      _host(
        locale: 'ar',
        hours: const [
          OpeningWindow(weekday: 5, opens: '00:00', closes: '00:00'),
          OpeningWindow(weekday: 6, opens: '00:00', closes: '00:00'),
        ],
      ),
    );
    expect(find.text('الجمعة - السبت: 24 ساعة'), findsOneWidget);
  });
}
