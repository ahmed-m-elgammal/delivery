// The change between this window and the window before it, in percent. A
// window with no earlier figure, or an earlier figure of zero, has no
// percentage: the badge then says there is nothing to compare with rather
// than inventing a number.
export function percentChange(current: number | null, previous: number | null): number | null {
  if (current === null || previous === null) return null;
  if (previous === 0) return null;
  return ((current - previous) / Math.abs(previous)) * 100;
}
