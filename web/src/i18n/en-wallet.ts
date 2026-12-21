// Wallet queue copy (en); merged with the admin strings in index.tsx.
export const enWallet: Record<string, string> = {
  'admin.nav.wallet': 'Wallet payments',
  'admin.wallet.title': 'Wallet payments',
  'admin.wallet.subtitle':
    'Every message the phone received, one row each: the amount, who sent it, the transaction code, the order it paid and what happened to it.',
  'admin.wallet.cap.dayLeft': 'left today',
  'admin.wallet.cap.monthLeft': 'left this month',
  'admin.wallet.cap.fullDay':
    'Both wallets are full for today. Customers pay cash on delivery until midnight.',
  'admin.wallet.cap.fullMonth':
    'Both wallets are full for the month. Customers pay cash on delivery until the first of next month.',
  'admin.wallet.col.sender': 'Sender',
  'admin.wallet.col.order': 'Order',
  'admin.wallet.col.wallet': 'Wallet',
  'admin.wallet.col.sim': 'SIM',
  'admin.wallet.col.outcome': 'Outcome',
  'admin.wallet.filter.all': 'Everything',
  'admin.wallet.outcome.matched': 'Matched',
  'admin.wallet.outcome.waiting': 'Waiting for an order',
  'admin.wallet.outcome.unmatched': 'Unmatched',
  'admin.wallet.outcome.duplicate': 'Duplicate',
  'admin.wallet.outcome.outgoing': 'Outgoing',
  'admin.wallet.warn.unconfigured': 'Not one of our wallets',
  'admin.wallet.outcome.refund': 'Refund owed',
  'admin.wallet.cap.oneOutForMonth':
    'One number is out for the month and the other is full for today. Customers pay cash on delivery until midnight, and until the first of next month on the number that is out.',
  'admin.wallet.outcome.dismissed': 'Dismissed',
  'admin.wallet.empty.title': 'No messages yet',
  'admin.wallet.empty.hint': 'Nothing has arrived yet. When the phone receives a wallet message it lands here, one row each.',
  'admin.wallet.empty.filtered.title': 'Nothing in this state',
  'admin.wallet.empty.filtered.hint': 'No message is in the state you picked. Choose everything to see them all.',
  'admin.wallet.col.received': 'Received',
  'admin.wallet.col.amount': 'Amount',
  'admin.wallet.col.reference': 'Transaction code',
  'admin.wallet.col.payer': 'Paid from',
  'admin.wallet.col.chain': 'Balance',
  'admin.wallet.col.message': 'Message',
  'admin.wallet.col.actions': 'Decision',
  'admin.wallet.none': '—',
  'admin.wallet.chain.ok': 'Chains',
  'admin.wallet.chain.broken': 'Does not chain',
  'admin.wallet.chain.unknown': 'No previous message',
  'admin.wallet.parse.parsed': 'Read completely',
  'admin.wallet.parse.partial': 'Missing a field',
  'admin.wallet.parse.unparsed': 'Not a transfer',
  'admin.wallet.attach': 'Attach to an order',
  'admin.wallet.dismiss': 'Dismiss',
  'admin.wallet.attach.title': 'Which order did this pay?',
  'admin.wallet.attach.hint':
    'If the right order is not in the list, find it by its code, the customer name or the phone on it. The message becomes that order’s payment and can never pay another.',
  'admin.wallet.attach.searchLabel': 'Order code',
  'admin.wallet.attach.find': 'Find the order',
  'admin.wallet.attach.noMatches': 'No order found yet. Type a code and press find.',
  'admin.wallet.attach.confirm': 'Attach',
  'admin.wallet.dismiss.title': 'Dismiss this message?',
  'admin.wallet.dismiss.hint':
    'It leaves the queue and stays in the record with your reason. A message that is paying an order cannot be dismissed, and one you dismiss by mistake can be put back.',
  'admin.wallet.dismiss.reasonLabel': 'Why is it not ours?',
  'admin.wallet.dismiss.confirm': 'Dismiss it',
  'admin.wallet.failure.unavailable': 'The screen could not reach the server. Try again.',
  'admin.wallet.failure.adminOnly': 'Only an admin can do this.',
  'admin.wallet.failure.notFound': 'That message or order no longer exists.',
  'admin.wallet.failure.alreadyDecided': 'That message has already been decided.',
  'admin.wallet.failure.orderPaid': 'That order is already paid.',
  'admin.wallet.failure.noReason': 'Write why it is dismissed.',
  'admin.wallet.failure.notDismissed': 'That message is not dismissed, so there is nothing to put back.',
  'admin.wallet.failure.noPhone': 'That order has no phone number, so the text cannot be sent.',
  'admin.wallet.failure.noAmount':
    'That message has no amount we could read. Say what the transfer was for and try again.',
  'admin.wallet.failure.unknown': 'That did not work. Try again.',
  'admin.wallet.failure.paidBack':
    'This transfer was already paid back to the customer’s balance on {date}, so it cannot pay an order.',
  'admin.wallet.failure.paidBackNoDate':
    'This transfer was already paid back to the customer’s balance, so it cannot pay an order.',
  'admin.wallet.failure.settled':
    'That order has already been settled, so a transfer cannot pay it now.',
  'admin.wallet.failure.orderCancelled':
    'That order was cancelled, so this transfer is a refund to arrange, not a payment for it.',
  'admin.wallet.failure.amountDiffers':
    'This transfer is for a different amount than the order, so it cannot pay it.',
  'admin.wallet.cap.failedTitle': 'The limits could not be read',
  'admin.wallet.cap.failed':
    'This is not the same as no limit. The screen could not reach the server for these numbers, so check again before you rely on them.',
  'admin.wallet.count': '{shown} of {total}',
  'admin.wallet.loadMore': 'Show the next page',
  'admin.wallet.restore': 'Put back in the queue',
  'admin.wallet.attach.suggested': 'Orders for this amount, nearest in time first',
  'admin.wallet.attach.suggestedNone':
    'No open order is for {amount}. Search by the order code, the customer name or the phone below.',
  'admin.wallet.attach.suggestedNoAmount':
    'This message carries no amount we could read, so there is nothing to match it to. Say what the transfer was for, then find the order by its code, the customer name or the phone below.',
  'admin.wallet.attach.amountLabel': 'What was the transfer for?',
  'admin.wallet.attach.amountHint':
    'In pounds, and it has to be the order total: the server refuses to settle an order for any other amount.',
  'admin.wallet.dismiss.reversible':
    'The customer is not told. If this was their payment, the money is in the wallet and no order has it.',
  'admin.wallet.sends.title': 'Confirmations that did not send',
  'admin.wallet.sends.hint':
    'The customer paid and their confirmation text did not go out. Send it again, or tell them yourself.',
  'admin.wallet.sends.phone': 'Phone',
  'admin.wallet.sends.attempts': 'Tries',
  'admin.wallet.sends.error': 'What happened',
  'admin.wallet.sends.retry': 'Send again',
  'admin.wallet.sends.failed': 'The confirmation texts could not be read just now.',
};
