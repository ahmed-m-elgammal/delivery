// The demo build has no backend, so nothing it reads can fail on its own. A
// refresh that failed while rows are on screen is a state people need to see, so
// the demo can be told to fail: `?demoFail=1` makes every read after the first
// one throw, and `?demoFail=first` makes the first one throw as well. The counter
// is per key, so one screen's demo cannot make another's fail, and the parameter
// only exists in a build with no backend. `?demoFail=denied` is the other state
// nobody can otherwise see: a read the account is not allowed to make at all.
const reads = new Map<string, number>();

export function demoReadFailed(key: string): boolean {
  if (typeof window === 'undefined') return false;
  const asked = new URLSearchParams(window.location.search).get('demoFail');
  const seen = (reads.get(key) ?? 0) + 1;
  reads.set(key, seen);
  // `first` is the load that never arrived: the screen has nothing to keep, so
  // it shows the error state. `1` is the refresh that broke with rows up.
  if (asked === 'first') return true;
  return asked === '1' && seen > 1;
}

/** `?demoFail=denied`: the read is refused for want of a session or a permission. */
export function demoReadDenied(): boolean {
  if (typeof window === 'undefined') return false;
  return new URLSearchParams(window.location.search).get('demoFail') === 'denied';
}
