// Plain-language layer for the live board (en); merged with the admin strings
// in index.tsx.
export const enBoardPlain: Record<string, string> = {
  'admin.plain.board.summaryTitle': 'Live right now',
  'admin.plain.board.lead': '{total} orders are live: {parts}.',
  'admin.plain.board.means':
    'Every column is a stage of the order. The card at the top of a column has waited longest, so that is the one to chase.',
  'admin.plain.board.longest': 'Waiting longest: {code} from {vendor}, open {minutes} minutes.',
  'admin.plain.board.byStage': 'Where the work sits',
  'admin.plain.board.column.act': 'Someone has to act here.',
  'admin.plain.board.column.moving': 'In progress, nobody is blocked.',
  'admin.plain.board.column.problem': 'Something went wrong on these.',
};
