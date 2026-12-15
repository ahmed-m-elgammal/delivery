import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/rider_account.dart';

/// The refusal a `rider:<code>` server error stands for, or null for any other
/// error. One map for every rider write, because 0090, 0180 and anything the
/// server grows later answer in one family: a code the client does not know is
/// null here, and the caller shows "didn't change" rather than a guess.
RiderRefusal? riderRefusalFromError(PostgrestException e) {
  const codes = {
    'rider:active_part': RiderRefusalCode.activePart,
    'rider:cash_unsettled': RiderRefusalCode.cashUnsettled,
    'rider:no_rider_row': RiderRefusalCode.noRiderRow,
    'rider:not_a_rider': RiderRefusalCode.notARider,
    // 0180's three: the shift's own answers
    'rider:shift_open': RiderRefusalCode.shiftOpen,
    'rider:no_open_shift': RiderRefusalCode.noOpenShift,
    'rider:no_shift': RiderRefusalCode.noShift,
  };
  for (final entry in codes.entries) {
    if (e.message.contains(entry.key)) return RiderRefusal(entry.value);
  }
  return null;
}
