// Window against window. The RPCs return one window, so the only honest
// comparison without a database change is inside a window that already has a
// daily series: the last N days against the N days before them.
import { deltaPercent } from '../../../components/charts/chart-scale.ts';

export interface WindowCompare {
  current: number;
  previous: number;
  /** Percentage change, or null when the earlier window was zero. */
  change: number | null;
}

/**
 * Compare the newest `days` rows against the `days` rows before them.
 * Rows arrive newest first. Null when the window does not hold both halves,
 * so a short window never invents a comparison.
 */
export function compareWindows<T>(
  rows: T[],
  pick: (row: T) => number,
  days: number,
  mode: 'sum' | 'mean' = 'sum',
): WindowCompare | null {
  if (days <= 0 || rows.length < days * 2) return null;
  const recent = rows.slice(0, days);
  const prior = rows.slice(days, days * 2);
  const aggregate = (slice: T[]): number => {
    const total = slice.reduce((sum, row) => sum + pick(row), 0);
    return mode === 'sum' ? total : total / slice.length;
  };
  const current = aggregate(recent);
  const previous = aggregate(prior);
  return { current, previous, change: deltaPercent(current, previous) };
}
