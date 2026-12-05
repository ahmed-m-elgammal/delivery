// The top bar's status copy, kept pure so the rule the screen is judged on can
// be tested: the pill is the branch's own state (opening hours or a closure),
// never the vendor's manual pause, which has its own switch.
export interface TopbarStatusInput {
  isOpen: boolean;
  /** A closure, not the weekly hours, is what keeps the branch closed now. */
  closedByClosure: boolean;
  /** The manual pause. Present so the rule is visible: it changes nothing here. */
  paused: boolean;
}

export interface TopbarStatusCopy {
  /** True when the hours say open: on a phone nothing is shown for it. */
  quiet: boolean;
  statusKey: string;
  statusTone: 'success' | 'neutral';
  /** The line under the pill, saying where the state comes from. */
  reasonKey: string;
}

export function topbarStatus({ isOpen, closedByClosure }: TopbarStatusInput): TopbarStatusCopy {
  if (isOpen) {
    return {
      quiet: true,
      statusKey: 'header.vendorStatusOpen',
      statusTone: 'success',
      reasonKey: 'topbar.statusByHours',
    };
  }
  return {
    quiet: false,
    statusKey: 'header.vendorStatusClosed',
    statusTone: 'neutral',
    reasonKey: closedByClosure ? 'topbar.statusClosure' : 'topbar.statusByHours',
  };
}
