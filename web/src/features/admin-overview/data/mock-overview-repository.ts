import { buildOverview } from '../domain/overview';
import type { AdminOverviewRepository } from '../domain/overview-repository';
import { DEMO_COMMISSION_PCT, DEMO_ORDERS, DEMO_TODAY } from './fixtures';

/** Days shown in the recent table. */
export const OVERVIEW_DAYS = 7;

export const adminOverviewRepository: AdminOverviewRepository = {
  load: () =>
    Promise.resolve(buildOverview(DEMO_ORDERS, DEMO_TODAY, DEMO_COMMISSION_PCT, OVERVIEW_DAYS)),
};
