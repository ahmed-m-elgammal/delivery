import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/promo_carousel.dart';
import 'package:catalog/src/presentation/widgets/promo_carousel_dots.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _promos = [
  Promo(
    badgeEn: 'A',
    badgeAr: 'أ',
    titleEn: 'One',
    titleAr: 'واحد',
    subtitleEn: 'x',
    subtitleAr: 'س',
  ),
  Promo(
    badgeEn: 'B',
    badgeAr: 'ب',
    titleEn: 'Two',
    titleAr: 'اثنان',
    subtitleEn: 'y',
    subtitleAr: 'ص',
  ),
];

Widget _host(List<Promo> promos) => MaterialApp(
  home: Scaffold(body: PromoCarousel(promos: promos)),
);

int _activeDot(WidgetTester tester) => tester
    .widget<PromoCarouselDots>(find.byType(PromoCarouselDots))
    .activeIndex;

/// One auto-advance: the hold elapses, then the page animation runs.
Future<void> _advance(WidgetTester tester) async {
  await tester.pump(AppMotion.carouselAdvance);
  await tester.pump(AppMotion.page);
  await tester.pump();
}

void main() {
  testWidgets('the carousel advances on its own and wraps around', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_promos));
    expect(_activeDot(tester), 0);
    await _advance(tester);
    expect(_activeDot(tester), 1);
    await _advance(tester);
    expect(_activeDot(tester), 0);
  });

  testWidgets('a finger down pauses the advance until it lifts', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_promos));
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await tester.pump();
    await tester.pump(AppMotion.carouselAdvance * 2);
    expect(_activeDot(tester), 0);
    await finger.up();
    await tester.pump();
    await _advance(tester);
    expect(_activeDot(tester), 1);
  });

  testWidgets('motion off leaves the carousel where it is', (tester) async {
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    await tester.pumpWidget(_host(_promos));
    await tester.pump(AppMotion.carouselAdvance * 2);
    expect(_activeDot(tester), 0);
  });

  testWidgets('one promo never auto-advances and shows no dots', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_promos.take(1).toList()));
    await tester.pump(AppMotion.carouselAdvance * 2);
    expect(find.byType(PromoCarouselDots), findsNothing);
  });
}
