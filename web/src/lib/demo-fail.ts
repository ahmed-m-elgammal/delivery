// The demo build has no backend, so nothing it reads can fail on its own. A
// refresh that failed while rows are on screen is a state people need to see, so
// the demo can be told to fail: `?demoFail=1` makes every read after the first
// one throw. The counter is per key, so one screen's demo cannot make another's
// fail, and the parameter only exists in a build with no backend.
const reads = new Map<string, number>();

export function demoReadFailed(key: string): boolean {
  if (typeof window === 'undefined') return false;
  const asked = new URLSearchParams(window.location.search).get('demoFail') === '1';
  const seen = (reads.get(key) ?? 0) + 1;
  reads.set(key, seen);
  return asked && seen > 1;
}
