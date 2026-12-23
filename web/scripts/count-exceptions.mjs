// Why each of these needs no count family. The rule is in check-count-callsites.mjs:
// a count that needs no agreeing noun - a page position, a duration with a unit,
// a list of names, an amount that arrives already formatted - is named here with
// its reason, so the next person reads a decision rather than a rule quietly
// bending. The check fails when a key here no longer interpolates a count.
export const EXCEPTIONS = new Map([
  ['admin.audit.count', '«{shown} من {total}»: two bare numbers, no noun to agree.'],
  ['admin.customers.range', '«{from} إلى {to} من {total}»: a page range, three bare numbers.'],
  ['admin.orders.moreItems', '«+{count} كمان»: the count has no noun after it.'],
  ['admin.orders.assign.carrying', '«شايل {count}»: the rider row says what is carried, so no noun follows the count.'],
  ['admin.stuck.count', '«متعطل دلوقتي: {count}»: a figure on its own; the card title carries the noun.'],
  ['insights.soldCount', '«اتباع {count}»: the item line carries the noun, so none follows the count.'],
  ['admin.money.settle.ofAll', '«من {all}»: a position in an of-all pair; the tile label carries the noun.'],
  ['admin.analytics.cash.atRiskHint', '«{hours} س»: a duration with its unit; «س» does not inflect for count.'],
  ['admin.analytics.cash.age', '«{hours} س»: the same unit, does not inflect.'],
  ['admin.orders.elapsedMinutes', '«{minutes} د»: a duration with its unit; «د» does not inflect.'],
  ['admin.orders.elapsedHours', '«{hours} س و{minutes} د»: two durations with their units.'],
  ['admin.plain.board.longest', '«{minutes} د»: a duration with its unit.'],
  ['admin.plain.orders.oldest', '«{minutes} د»: a duration with its unit.'],
  ['order.acceptedAt', '«{minutes} د»: a duration with its unit.'],
  ['order.riderAssigned', '«{minutes} د»: a duration with its unit.'],
  ['admin.orders.itemLine', '«{qty}× {name}»: a quantity against its item name, the multiplication sign carries it.'],
  ['admin.orders.refusal.count', '«{used} من {max}»: two bare numbers, no noun to agree.'],
  ['admin.settings.error.range', '«من {min} إلى {max}»: two bare numbers.'],
  ['menu.showing', '«من {first} لـ {last}»: a page range, no noun after either number; the noun follows the total, which is routed.'],
  ['hours.splitWarning', '«{days}»: a list of day names, not a count.'],
  ['list.capped.of', '«{shown} من {total}»: a page position, two bare numbers.'],
  ['approvals.matching', '«{shown} من {total}»: the same page position over the approvals queue.'],
  ['admin.wallet.count', '«{shown} من {total}»: a page position over the wallet ledger, two bare numbers.'],
  ['admin.withdrawals.count', '«مستنيين: {count}»: the noun comes first and the number closes the line, so nothing follows the count to agree with it.'],
  ['admin.withdrawals.history.countLast', '«آخر {shown}»: the number closes the line and nothing follows it to agree with.'],
  ['admin.withdrawals.history.countOf', '«آخر {shown} من {total}»: two bare numbers, the same shape as the ledger page count.'],
  ['admin.withdrawals.hours', '«{hours} ساعة»: a duration with its unit; «ساعة» does not inflect for count.'],
]);
