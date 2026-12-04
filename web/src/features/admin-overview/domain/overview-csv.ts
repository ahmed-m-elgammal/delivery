import { piastersToEgp, toCsv } from '../../../lib/csv.ts';
import type { AdminOverview } from './overview.ts';

/** The recent-days table as a CSV the admin can open in a spreadsheet. Amounts in EGP. */
export function overviewCsv(overview: AdminOverview, header: string[]): string {
  return toCsv(
    header,
    overview.recentDays.map((day) => [
      day.day,
      day.placed,
      day.open,
      day.delivered,
      day.lost,
      piastersToEgp(day.salesPiasters),
      piastersToEgp(day.feesPiasters),
      piastersToEgp(day.incomePiasters),
    ]),
  );
}
