// The Wallets tab: the numbers customers pay, the limit on each, and what has
// arrived. Nothing here owns a value.
//
// Every number is a row in `settings` and every bound is a row in
// `setting_rules`, so the tab edits what the database already holds and
// update_settings stays the only writer (0049). A number that is not in the
// database reads as not set here, never as a default: the fallbacks inside
// wallet_cap_status are the server's business, not the screen's.
//
// The figures come from wallet_checkout_status (0246), which decides its own
// answers. This file shapes them for the screen; it never works out a cap or a
// remaining amount for itself.

import type {
  SettingDefinition,
  SettingKind,
  SettingValue,
} from '../../settings/domain/setting-definitions.ts';
import {
  boundsText,
  parseDraft,
  sameValue,
  toDraft,
  type DraftError,
  type SettingDraft,
} from '../../settings/domain/setting-values.ts';

/** The two cards the tab edits: the numbers, and the limits on them. */
export type WalletCard = 'numbers' | 'limits';

/** One row of the tab, and the settings key behind it. */
export interface WalletKey {
  key: string;
  card: WalletCard;
}

export const WALLET_KEYS: ReadonlyArray<WalletKey> = [
  { key: 'wallet_payment_number', card: 'numbers' },
  { key: 'wallet_payment_ussd_template', card: 'numbers' },
  { key: 'wallet_overflow_number', card: 'numbers' },
  { key: 'wallet_customer_payments_enabled', card: 'numbers' },
  { key: 'wallet_daily_cap', card: 'limits' },
  { key: 'wallet_monthly_cap', card: 'limits' },
];

export const WALLET_KEY_NAMES: ReadonlyArray<string> = WALLET_KEYS.map((item) => item.key);

export function keysOfCard(card: WalletCard): WalletKey[] {
  return WALLET_KEYS.filter((item) => item.card === card);
}

/** A key's rule row: what update_settings will accept for it. */
export interface WalletRule {
  key: string;
  kind: SettingKind;
  min: number | null;
  max: number | null;
  nullable: boolean;
}

/**
 * A key as the screen sees it, built from its rule instead of from a copy of the
 * bounds, so the field validates against exactly what the server enforces.
 * A key with no rule row has no definition: the tab shows its value and says it
 * cannot be edited here, because a field that always fails is a lie.
 */
export function definitionOf(item: WalletKey, rule: WalletRule | undefined): SettingDefinition | null {
  if (!rule) return null;
  return {
    key: item.key,
    group: 'wallet',
    kind: rule.kind,
    unit: 'none',
    min: rule.min ?? undefined,
    max: rule.max ?? undefined,
    nullable: rule.nullable,
  };
}

/** The bounds line under a field, in the units the field is typed in. */
export function boundsFor(
  item: WalletKey,
  rule: WalletRule | undefined,
): { min: string; max: string } | null {
  const definition = definitionOf(item, rule);
  if (!definition || definition.min === undefined || definition.max === undefined) return null;
  return boundsText(definition);
}

/** What the field holds before the admin touches it. */
export function draftFor(
  item: WalletKey,
  drafts: Record<string, SettingDraft>,
  saved: Record<string, SettingValue>,
  rules: Record<string, WalletRule>,
): SettingDraft {
  if (item.key in drafts) return drafts[item.key];
  const definition = definitionOf(item, rules[item.key]);
  if (!definition) return saved[item.key] === null || saved[item.key] === undefined ? '' : String(saved[item.key]);
  return toDraft(definition, saved[item.key]);
}

/** The live error on a field the admin has typed in; null when it is fine. */
export function fieldError(
  item: WalletKey,
  draft: SettingDraft | undefined,
  rules: Record<string, WalletRule>,
): DraftError | null {
  if (draft === undefined) return null;
  const definition = definitionOf(item, rules[item.key]);
  if (!definition) return null;
  const parsed = parseDraft(definition, draft);
  return parsed.ok ? null : parsed.error;
}

export interface CardChanges {
  changes: Record<string, SettingValue>;
  invalid: boolean;
}

/** One card's changes: only the fields that differ from what is saved. */
export function cardChanges(
  card: WalletCard,
  drafts: Record<string, SettingDraft>,
  saved: Record<string, SettingValue>,
  rules: Record<string, WalletRule>,
): CardChanges {
  const changes: Record<string, SettingValue> = {};
  let invalid = false;
  for (const item of keysOfCard(card)) {
    if (!(item.key in drafts)) continue;
    const definition = definitionOf(item, rules[item.key]);
    if (!definition) {
      invalid = true;
      continue;
    }
    const parsed = parseDraft(definition, drafts[item.key]);
    if (!parsed.ok) invalid = true;
    else if (!sameValue(parsed.value, saved[item.key])) changes[item.key] = parsed.value;
  }
  return { changes, invalid };
}

/** A settings row as it comes back from PostgREST. A malformed row is dropped. */
export function parseSettingRows(data: unknown): Record<string, SettingValue> {
  const out: Record<string, SettingValue> = {};
  if (!Array.isArray(data)) return out;
  for (const row of data) {
    const r = row as { key?: unknown; value?: unknown } | null;
    if (!r || typeof r.key !== 'string') continue;
    const value = r.value;
    if (value === null || typeof value === 'string' || typeof value === 'boolean') out[r.key] = value;
    else if (typeof value === 'number' && Number.isFinite(value)) out[r.key] = value;
  }
  return out;
}

function num(value: unknown): number | null {
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  // PostgREST answers a `numeric` column as a JSON string when it is too large
  // to be a float, and setting_rules.min_value is numeric
  if (typeof value === 'string' && value.trim() !== '' && Number.isFinite(Number(value))) return Number(value);
  return null;
}

function text(value: unknown): string | null {
  return typeof value === 'string' && value.trim() !== '' ? value.trim() : null;
}

export function parseRuleRows(data: unknown): Record<string, WalletRule> {
  const out: Record<string, WalletRule> = {};
  if (!Array.isArray(data)) return out;
  for (const row of data) {
    const r = row as Record<string, unknown> | null;
    if (!r || typeof r.key !== 'string' || typeof r.kind !== 'string') continue;
    out[r.key] = {
      key: r.key,
      kind: r.kind as SettingKind,
      min: num(r.min_value),
      max: num(r.max_value),
      nullable: r.nullable === true,
    };
  }
  return out;
}

/** One wallet's running totals, from wallet_checkout_status (0246). */
export interface WalletUsage {
  wallet: string;
  dayReceived: number;
  dayRemaining: number;
  monthReceived: number;
  monthRemaining: number;
  acceptsMore: boolean;
  monthFull: boolean;
}

export type WalletState = 'accepting' | 'fullDay' | 'fullMonth';

/** Why checkout is or is not offering a wallet, as wallet_checkout_status says. */
export type CheckoutReason = 'ok' | 'both_full_for_day' | 'both_full_for_month' | 'one_out_for_month';

export interface CheckoutStatus {
  /** The switch customers are gated by; off means cash on delivery only. */
  enabled: boolean;
  /** Whether any number can take a payment right now. */
  offersWallet: boolean;
  reason: CheckoutReason;
  wallets: WalletUsage[];
}

function reasonOf(value: unknown): CheckoutReason {
  if (value === 'both_full_for_month' || value === 'one_out_for_month' || value === 'both_full_for_day') {
    return value;
  }
  return 'ok';
}

/** A malformed answer is no figures at all, never a guessed one. */
export function parseCheckoutStatus(data: unknown): CheckoutStatus | null {
  const d = data as Record<string, unknown> | null;
  if (!d || !Array.isArray(d.wallets)) return null;
  const wallets: WalletUsage[] = [];
  for (const item of d.wallets) {
    const w = item as Record<string, unknown> | null;
    const wallet = w ? text(w.wallet) : null;
    if (!w || !wallet) continue;
    wallets.push({
      wallet,
      dayReceived: num(w.dayReceivedPiasters) ?? 0,
      dayRemaining: num(w.dayRemainingPiasters) ?? 0,
      monthReceived: num(w.monthReceivedPiasters) ?? 0,
      monthRemaining: num(w.monthRemainingPiasters) ?? 0,
      acceptsMore: w.acceptsMore === true,
      monthFull: w.monthFull === true,
    });
  }
  return {
    enabled: d.enabled === true,
    offersWallet: d.offersWallet === true,
    reason: reasonOf(d.reason),
    wallets,
  };
}

export function stateOf(usage: WalletUsage): WalletState {
  if (usage.acceptsMore) return 'accepting';
  return usage.monthFull ? 'fullMonth' : 'fullDay';
}

/** One row of the figures table: a slot, the number in it, and what it has taken. */
export interface WalletUsageRow {
  slot: 'main' | 'overflow';
  wallet: string | null;
  usage: WalletUsage | null;
}

export function usageRows(
  values: Record<string, SettingValue>,
  status: CheckoutStatus | null,
): WalletUsageRow[] {
  const main = text(values['wallet_payment_number']);
  const overflow = text(values['wallet_overflow_number']);
  const usageOf = (wallet: string | null) =>
    wallet === null ? null : (status?.wallets.find((w) => w.wallet === wallet) ?? null);
  return [
    { slot: 'main', wallet: main, usage: usageOf(main) },
    { slot: 'overflow', wallet: overflow, usage: usageOf(overflow) },
  ];
}
