/// The reasons a rider may record when the customer refuses the food, and the
/// two statuses they are legal from.
///
/// The list is the server's `refusal_reasons.actors` (0212) filtered to what a
/// rider may pick: the nine door reasons, never theft, which is an admin's
/// finding after a delivery. The codes are the wire values; the words live in
/// the localization files, so the list and its labels move together.
library;

/// The statuses a refusal is legal from: the rider is at the door with the
/// food. Not 'ready', where the food is still on the counter and refusing it
/// would be a vendor's problem, and not 'placed' or 'accepted'.
///
/// This is the same rule the server enforces (0214); the client repeats it only
/// to decide what to draw, and the server stays the authority.
const refusalAllowedStatuses = {'picked_up', 'on_the_way'};

/// The reason codes, in the order the sheet lists them.
const riderRefusalReasons = <String>[
  'wrong_item',
  'missing_item',
  'damaged',
  'cold_or_not_as_described',
  'late_past_promise',
  'changed_mind',
  'no_answer_at_the_door',
  'wrong_address',
  'rider_never_arrived',
];

/// A refusal is already recorded on this part: someone got there first.
class RefusalAlreadyRecordedException implements Exception {
  const RefusalAlreadyRecordedException();
}

/// This reason is not one this rider may record (theft, for instance).
class RefusalReasonNotAllowedException implements Exception {
  const RefusalReasonNotAllowedException();
}
