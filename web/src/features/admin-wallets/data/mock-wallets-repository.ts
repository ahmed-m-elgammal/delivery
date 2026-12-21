import type { SettingValue } from '../../settings/domain/setting-definitions.ts';
import type { WalletRule } from '../domain/wallets.ts';
import type { WalletsSnapshot, WalletsRepository } from '../domain/wallets-repository.ts';

// The demo build's Wallets tab: the numbers the migrations seed, a day's takings
// on each, and a save that sticks in memory. It is a seam, not a second source of
// truth: the shapes are the ones the Supabase repository returns, so the screen
// cannot tell which one it is drawing.

const MAIN = '01025846123';
const OVERFLOW = '01098765432';

const DEMO_VALUES: Record<string, SettingValue> = {
  wallet_payment_number: MAIN,
  wallet_payment_ussd_template: '*9*7*{price}*{number}#',
  wallet_overflow_number: OVERFLOW,
  // the seeded default (0247): nothing customer-facing is on until Ali turns it on
  wallet_customer_payments_enabled: false,
  wallet_daily_cap: 6000000,
  wallet_monthly_cap: 20000000,
};

const DEMO_RULES: Record<string, WalletRule> = {
  wallet_payment_number: { key: 'wallet_payment_number', kind: 'phone', min: null, max: null, nullable: false },
  wallet_payment_ussd_template: {
    key: 'wallet_payment_ussd_template',
    kind: 'template',
    min: null,
    max: null,
    nullable: false,
  },
  wallet_overflow_number: { key: 'wallet_overflow_number', kind: 'phone', min: null, max: null, nullable: true },
  wallet_customer_payments_enabled: {
    key: 'wallet_customer_payments_enabled',
    kind: 'bool',
    min: null,
    max: null,
    nullable: false,
  },
  wallet_daily_cap: { key: 'wallet_daily_cap', kind: 'piasters', min: 0, max: 100000000, nullable: false },
  wallet_monthly_cap: { key: 'wallet_monthly_cap', kind: 'piasters', min: 0, max: 1000000000, nullable: false },
};

function snapshot(values: Record<string, SettingValue>): WalletsSnapshot {
  return {
    values,
    rules: DEMO_RULES,
    checkout: {
      enabled: values['wallet_customer_payments_enabled'] === true,
      offersWallet: true,
      reason: 'ok',
      wallets: [
        {
          wallet: MAIN,
          dayReceived: 4150000,
          dayRemaining: 1850000,
          monthReceived: 12400000,
          monthRemaining: 7600000,
          acceptsMore: true,
          monthFull: false,
        },
        {
          wallet: OVERFLOW,
          dayReceived: 900000,
          dayRemaining: 5100000,
          monthReceived: 3100000,
          monthRemaining: 16900000,
          acceptsMore: true,
          monthFull: false,
        },
      ],
    },
  };
}

export function createMockWalletsRepository(): WalletsRepository {
  let values: Record<string, SettingValue> = { ...DEMO_VALUES };
  return {
    async load() {
      return snapshot(values);
    },
    async save(changes) {
      values = { ...values, ...changes };
    },
  };
}
