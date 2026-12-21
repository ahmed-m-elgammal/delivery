// The seam the Wallets tab reads through. The Supabase version reads the
// settings and the two admin calls the server already has; the demo version
// keeps a day of messages in memory. Both answer the same shape, so the screen
// cannot tell which one it is drawing.
import type { SettingValue } from '../../settings/domain/setting-definitions.ts';
import type { CheckoutStatus, WalletRule } from './wallets.ts';

export interface WalletsSnapshot {
  values: Record<string, SettingValue>;
  rules: Record<string, WalletRule>;
  /** null when the live figures could not be read: the tab says so. */
  checkout: CheckoutStatus | null;
}

export interface WalletsRepository {
  load(): Promise<WalletsSnapshot>;
  /** The one door in: update_settings checks the rules and writes the history. */
  save(changes: Record<string, SettingValue>): Promise<void>;
}
