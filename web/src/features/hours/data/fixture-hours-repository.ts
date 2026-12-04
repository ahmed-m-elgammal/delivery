import { WEEK_DAYS } from '@/features/branch/domain/branch-status';
import { cairoDayStart, type ClosureRow, type HoursRow } from '../domain/hours';
import type { HoursRepository, NewClosure, WeekRowInput } from './hours-repository';
import { WEEKDAY_BY_DAY } from '../domain/hours';

/**
 * The review build, with no backend: the same week the screen used to hold in
 * local state, and the one closure the branch fixture carries. Saving moves the
 * fixture, so the unsaved line clears and a refusal cannot be faked.
 */
export function createFixtureHoursRepository(): HoursRepository {
  let week: WeekRowInput[] = WEEK_DAYS.filter((day) => !day.closed).map((day) => ({
    weekday: WEEKDAY_BY_DAY[day.key],
    opens: day.opensAt,
    closes: day.closesAt,
  }));

  let closures: ClosureRow[] = [
    {
      id: 'cl-1',
      startsAt: new Date(cairoDayStart('2027-01-07')).toISOString(),
      endsAt: new Date(cairoDayStart('2027-01-08')).toISOString(),
      reasonAr: 'عيد الميلاد المجيد',
      reasonEn: 'Coptic Christmas',
    },
  ];

  return {
    async load(branchId) {
      const rows: HoursRow[] = week.map((row) => ({
        branchId,
        weekday: row.weekday,
        opens: `${row.opens}:00`,
        closes: `${row.closes}:00`,
      }));
      return { rows, closures: closures.map((closure) => ({ ...closure })) };
    },

    async saveWeek(_branchId, rows) {
      week = rows.map((row) => ({ ...row }));
    },

    async addClosure(_branchId, closure: NewClosure) {
      const created: ClosureRow = { id: `cl-${closures.length + 1}`, ...closure };
      closures = [...closures, created];
      return created;
    },

    async removeClosure(closureId) {
      closures = closures.filter((closure) => closure.id !== closureId);
    },
  };
}
