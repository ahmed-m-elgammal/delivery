import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_home_tabs.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/account_harness.dart';

/// The tab strip on the narrowest phone the app supports, at the largest text
/// scale it is designed for. A chip whose word is cut, or whose corner leaves
/// the track, is the defect this file exists to catch.
void main() {
  Future<void> pump(
    WidgetTester t, {
    required Locale locale,
    required double scale,
  }) => pumpRider(
    t,
    Scaffold(
      body: RiderHomeTabs(
        index: 1,
        onSelected: (_) {},
        now: const SizedBox(),
        money: const SizedBox(),
        history: const SizedBox(),
      ),
    ),
    locale: locale,
    scale: scale,
    width: 320,
  );

  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets(
        'every word is whole and inside the track at 320 on '
        '${locale.languageCode} at $scale',
        (t) async {
          await pump(t, locale: locale, scale: scale);
          final l10n = RiderLocalizations.of(
            t.element(find.byType(RiderHomeTabs)),
          );
          final track = t.getRect(find.byKey(RiderHomeTabs.trackKey));
          for (final word in [
            l10n.riderDoneTabNow,
            l10n.riderDoneTabDone,
            l10n.riderDoneTabHistory,
          ]) {
            final paragraph = t.renderObject<RenderParagraph>(find.text(word));
            expect(
              paragraph.size.width,
              greaterThanOrEqualTo(
                paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5,
              ),
              reason: '"$word" is cut',
            );
            final chip = t.getRect(
              find.ancestor(of: find.text(word), matching: find.byType(AppChip)),
            );
            expect(
              chip.left,
              greaterThanOrEqualTo(track.left - 0.5),
              reason: '"$word" leaves the track on the left',
            );
            expect(
              chip.right,
              lessThanOrEqualTo(track.right + 0.5),
              reason: '"$word" leaves the track on the right',
            );
            expect(
              chip.height,
              greaterThanOrEqualTo(48),
              reason: '"$word" has a tap target under 48',
            );
          }
        },
      );
    }
  }
}
