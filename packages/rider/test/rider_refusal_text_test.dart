import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_refusal_text.dart';

void main() {
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    group('refusal sentences in ${locale.languageCode}', () {
      late RiderLocalizations l10n;
      setUp(() async => l10n = await RiderLocalizations.delegate.load(locale));

      test('every server code has a real sentence in every wording', () {
        for (final code in RiderRefusalCode.values) {
          for (final deletion in [true, false]) {
            for (final canCall in [true, false]) {
              final text = riderRefusalText(
                l10n,
                code,
                deletion: deletion,
                canCallSupport: canCall,
              );
              final why = '$code deletion=$deletion canCall=$canCall';
              expect(text.trim(), isNotEmpty, reason: why);
              expect(text.contains('rider:'), isFalse, reason: 'raw code: $why');
              expect(text.contains('RiderRefusalCode'), isFalse, reason: why);
            }
          }
        }
      });

      test('the three refusals say three different things', () {
        String t(RiderRefusalCode c) => riderRefusalText(
          l10n,
          c,
          deletion: true,
          canCallSupport: true,
        );
        final sentences = {
          t(RiderRefusalCode.activePart),
          t(RiderRefusalCode.cashUnsettled),
          t(RiderRefusalCode.noRiderRow),
        };
        expect(sentences, hasLength(3));
      });

      test('offline and deletion wording differ for an unfinished order', () {
        expect(
          riderRefusalText(
            l10n,
            RiderRefusalCode.activePart,
            deletion: true,
            canCallSupport: true,
          ),
          isNot(
            riderRefusalText(
              l10n,
              RiderRefusalCode.activePart,
              deletion: false,
              canCallSupport: true,
            ),
          ),
        );
      });

      test('Call support is dropped from the no-rider-row line when hidden', () {
        final withCall = riderRefusalText(
          l10n,
          RiderRefusalCode.noRiderRow,
          deletion: false,
          canCallSupport: true,
        );
        final without = riderRefusalText(
          l10n,
          RiderRefusalCode.noRiderRow,
          deletion: false,
          canCallSupport: false,
        );
        expect(without, isNot(withCall));
        expect(withCall.startsWith(without.replaceAll(RegExp(r'[.。]$'), '')), isTrue);
      });
    });
  }
}
