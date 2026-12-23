// Wallets tab copy (en). The numbers and the limits themselves are never here:
// they come from the settings table, and the tab says "not set" rather than
// printing a default the code happens to carry.
export const enWallets: Record<string, string> = {
  'admin.nav.wallets': 'Wallets',
  'admin.wallets.title': 'Wallets',
  'admin.wallets.subtitle':
    'The numbers customers pay, the limit on each, and what has arrived on them.',
  'admin.wallets.switchOff':
    'Customers do not see Vodafone Cash at checkout yet. Until you switch it on below, every order pays cash on delivery; the messages that arrive are still recorded.',

  'admin.wallets.numbers.title': 'The numbers',
  'admin.wallets.numbers.hint':
    'Saved as settings, so the checkout, the phone and this screen all read the same row. Nothing here is written into the code.',

  'admin.wallets.limits.title': 'The limits',
  'admin.wallets.limits.hint':
    'When a number reaches its limit it stops being offered, and customers pay cash on delivery until it resets.',
  'admin.wallets.limits.note':
    'Each number has its own limit and its own day and month, counted in Cairo time. Lowering a limit does not cancel a payment already in flight: the next checkout reads the new number.',

  'admin.wallets.f.wallet_payment_number.label': 'The number customers pay',
  'admin.wallets.f.wallet_payment_number.hint':
    'Shown at checkout. The phone watches this number for the transfer messages.',
  'admin.wallets.f.wallet_payment_ussd_template.label': 'The code the phone dials',
  'admin.wallets.f.wallet_payment_ussd_template.hint':
    'The USSD string behind the pay button: the amount and the wallet number are filled in where the code has a hole. It has to contain both, or the phone dials the wrong amount or the wrong wallet.',
  'admin.wallets.f.wallet_overflow_number.label': 'The second number',
  'admin.wallets.f.wallet_overflow_number.hint':
    'Offered when the first number is full for the day. Leave it empty if there is no second SIM.',
  'admin.wallets.f.wallet_customer_payments_enabled.label': 'Customers can pay by wallet',
  'admin.wallets.f.wallet_customer_payments_enabled.hint':
    'Off means cash on delivery only. The ledger keeps recording messages either way.',
  'admin.wallets.f.wallet_daily_cap.label': 'Most one number takes in a day',
  'admin.wallets.f.wallet_daily_cap.hint': 'Counted per number, from midnight to midnight in Cairo.',
  'admin.wallets.f.wallet_monthly_cap.label': 'Most one number takes in a month',
  'admin.wallets.f.wallet_monthly_cap.hint': 'Counted per number, from the first of the month in Cairo.',

  'admin.wallets.bounds': 'Allowed: {min} to {max} EGP',
  'admin.wallets.notSet': 'Not set',
  'admin.wallets.on': 'On',
  'admin.wallets.off': 'Off',
  'admin.wallets.none': '—',
  'admin.wallets.ruleMissing': 'This one cannot be changed here: its rule is missing from the database.',
  'admin.wallets.save': 'Save',
  'admin.wallets.saving': 'Saving…',
  'admin.wallets.saved': 'Saved',
  'admin.wallets.discard': 'Discard',

  'admin.wallets.error.title': 'The wallets could not be read',
  'admin.wallets.error.hint': 'The screen could not reach the settings. Try again.',
  'admin.wallets.error.required': 'This cannot be empty.',
  'admin.wallets.error.invalid': 'That is not a number.',
  'admin.wallets.error.range': 'Outside what is allowed: {min} to {max}.',

  'admin.wallets.fail.forbidden': 'Only an admin can change these numbers.',
  'admin.wallets.fail.invalid_value': 'The server refused {label}. Check it and try again.',
  'admin.wallets.fail.unknown_setting': 'The server does not know {label}.',
  'admin.wallets.fail.nothing_to_save': 'Nothing changed.',
  'admin.wallets.fail.failed': 'That did not save. Try again.',

  'admin.wallets.usage.title': 'Where the limit stands',
  'admin.wallets.usage.hint':
    'What each number has taken today and this month against its limit, and what is left.',
  'admin.wallets.usage.unavailable': 'The live figures could not be read just now. Everything above still saves.',
  'admin.wallets.usage.col.slot': 'Which',
  'admin.wallets.usage.col.number': 'Number',
  'admin.wallets.usage.col.today': 'Today',
  'admin.wallets.usage.col.leftToday': 'Left today',
  'admin.wallets.usage.col.month': 'This month',
  'admin.wallets.usage.col.leftMonth': 'Left this month',
  'admin.wallets.usage.col.state': 'State',
  'admin.wallets.usage.slot.main': 'Main',
  'admin.wallets.usage.slot.overflow': 'Second',
  'admin.wallets.usage.state.accepting': 'Taking payments',
  'admin.wallets.usage.state.fullDay': 'Full for today',
  'admin.wallets.usage.state.fullMonth': 'Full for the month',
  'admin.wallets.usage.notSetHint': 'No number yet, so customers are never offered it.',

  // The change log on the Settings screen names a key through this key, so a
  // wallet change reads there as a name and not as `wallet_daily_cap`.
  'admin.settings.s.wallet_payment_number.label': 'The wallet number customers pay',
  'admin.settings.s.wallet_payment_ussd_template.label': 'The USSD code the phone dials',
  'admin.settings.s.wallet_overflow_number.label': 'The second wallet number',
  'admin.settings.s.wallet_customer_payments_enabled.label': 'Customers can pay by wallet',
  'admin.settings.s.wallet_daily_cap.label': 'The daily wallet limit',
  'admin.settings.s.wallet_monthly_cap.label': 'The monthly wallet limit',
};
