// What the status card says and offers, decided once and without a locale.
//
// The card is the place a vendor reads "am I taking orders", so the answer must
// not depend on the language it is read in: the same week, closures and pause
// pick the same line in Arabic and in English, and only the words change.

export interface StatusInput {
  /** Inside a saved window and outside every closure. */
  isOpen: boolean;
  /** A closure is what keeps it closed right now. */
  closedByClosure: boolean;
  /** The busy pause is running. */
  paused: boolean;
}

export type StatusTone = 'neutral' | 'warning' | 'success';
/** close: write a closure from now; reopen: drop the closure covering now. */
export type StatusAction = 'close' | 'reopen' | 'none';

export interface StatusView {
  textKey: string;
  hintKey: string;
  pillKey: string;
  tone: StatusTone;
  action: StatusAction;
}

export function statusFor({ isOpen, closedByClosure, paused }: StatusInput): StatusView {
  if (!isOpen) {
    return closedByClosure
      ? {
          textKey: 'hours.closedNow',
          hintKey: 'hours.closedByClosureHint',
          pillKey: 'header.vendorStatusClosed',
          tone: 'neutral',
          action: 'reopen',
        }
      : {
          textKey: 'hours.closedNow',
          hintKey: 'hours.closedByHoursHint',
          pillKey: 'header.vendorStatusClosed',
          tone: 'neutral',
          action: 'none',
        };
  }
  if (paused) {
    return {
      // the pause's end time is printed once, in the top bar, which every
      // screen carries; the card says the state and leaves the clock alone
      textKey: 'hours.pausedNow',
      hintKey: 'hours.closeHint',
      pillKey: 'header.paused',
      tone: 'warning',
      action: 'close',
    };
  }
  return {
    textKey: 'hours.openNow',
    hintKey: 'hours.closeHint',
    pillKey: 'header.vendorStatusOpen',
    tone: 'success',
    action: 'close',
  };
}
