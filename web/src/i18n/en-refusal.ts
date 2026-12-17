// Record-a-refusal copy (en); merged with the admin strings in index.tsx.
export const enRefusal: Record<string, string> = {
  'admin.orders.refusal.menu': 'Customer refused it',
  'admin.orders.refusal.title': 'Record that the customer refused this order?',
  'admin.orders.refusal.hint': 'The order is cancelled and the money entries are written. The customer counts toward the refusal flag. This cannot be undone.',
  'admin.orders.refusal.part': 'Which vendor part',
  'admin.orders.refusal.noneYet':
    'No bag of this order is at the door yet. A refusal is recorded while the rider is at the door: picked up or on the way, or ready for pickup on a pickup order.',
  'admin.orders.refusal.reason': 'Reason',
  'admin.orders.refusal.count': '{used} of {max}',
  'admin.orders.refusal.confirm': 'Yes, record the refusal',
  'admin.orders.refusal.keep': 'Not now',
  'admin.orders.refusal.note': 'Note for the record (admin only)',
  'admin.orders.refusal.failure.noReason': 'Pick a reason first.',
  'admin.orders.refusal.failure.wrongStep':
    'A refusal is recorded while the rider is at the door: picked up or on the way, or ready for pickup on a pickup order.',
  'admin.orders.refusal.failure.reasonNotAllowed': 'That reason is not one an admin records.',
  'admin.orders.refusal.failure.held': 'This order is held for a confirmation call. Release the hold first.',
  'admin.orders.refusal.failure.unknownReason': 'That reason does not exist.',
  'admin.orders.refusal.failure.tooLong': 'The reason is too long. Keep it under 200 characters.',
  'admin.orders.refusal.failure.partNotFound': 'This order part was not found. Reload the list.',
  'admin.orders.refusal.failure.alreadyRecorded': 'A refusal is already recorded on this part.',
  'admin.orders.refusal.failure.closed': 'This part is already closed, so it cannot be refused.',
  'admin.orders.refusal.failure.notAllowed': 'Only an admin can record a refusal.',
  'admin.orders.refusal.failure.unavailable': 'That did not go through. Try again.',
};
