import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('each server code maps to its own refusal', () {
    for (final (text, code) in [
      ('rider:active_part', RiderRefusalCode.activePart),
      ('rider:cash_unsettled', RiderRefusalCode.cashUnsettled),
      ('rider:no_rider_row', RiderRefusalCode.noRiderRow),
      ('rider:not_a_rider', RiderRefusalCode.notARider),
    ]) {
      final r = riderRefusalFromError(PostgrestException(message: text));
      expect(r?.code, code, reason: text);
    }
  });

  test('an error with no known code is not a refusal', () {
    expect(
      riderRefusalFromError(PostgrestException(message: 'rider:something_new')),
      isNull,
    );
    expect(riderRefusalFromError(PostgrestException(message: 'boom')), isNull);
  });

  test('the code is found inside a longer message', () {
    final r = riderRefusalFromError(
      PostgrestException(message: 'P0001: rider:active_part (order 7)'),
    );
    expect(r?.code, RiderRefusalCode.activePart);
  });
}
