// Plain-language layer for the riders list (en); merged with the admin strings
// in index.tsx.
export const enRidersPlain: Record<string, string> = {
  'admin.plain.riders.summaryTitle': 'Where you stand today',
  'admin.plain.riders.leadOne':
    'You have 1 rider: {approved} approved, {requested} waiting for your answer, {stopped} not riding.',
  'admin.plain.riders.lead':
    'You have {total} riders: {approved} approved, {requested} waiting for your answer, {stopped} not riding.',
  'admin.plain.riders.leadNone': 'No riders on this page right now.',
  'admin.plain.riders.means':
    'Only an approved rider can take deliveries. A request waits until you approve it, and revoking takes riding away.',
  'admin.plain.riders.tileApproved': 'Approved',
  'admin.plain.riders.tileApprovedHint': 'Can take deliveries',
  'admin.plain.riders.tileRequested': 'Waiting for you',
  'admin.plain.riders.tileRequestedHint': 'Asked to ride, needs your answer',
  'admin.plain.riders.tileStopped': 'Not riding',
  'admin.plain.riders.tileStoppedHint': 'Refused or had riding taken away',
  'admin.plain.riders.oweTitle': 'Who owes you money',
  'admin.plain.riders.oweEmpty': 'Nobody on this list owes money.',
  'admin.plain.riders.hint.requested': 'Asked to ride, waiting for your answer.',
  'admin.plain.riders.hint.rejected': 'Was not approved to ride.',
  'admin.plain.riders.hint.revoked': 'Had riding taken away.',
  'admin.plain.riders.hint.online': 'Approved and online now.',
  'admin.plain.riders.hint.offline': 'Approved but offline now.',
};
