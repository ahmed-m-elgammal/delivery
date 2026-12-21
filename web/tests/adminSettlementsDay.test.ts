// The day control on the settlements screen: the hook has to read the window it
// was just given, in the same tick the day changed, or every pick lands one day
// behind. Driven in a real DOM against the real hook, with the repository's
// statement read recorded.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const dom = new JSDOM('<!doctype html><html><body></body></html>', {
  url: 'http://localhost/admin/settlements/',
  pretendToBeVisual: true,
});
const win = dom.window as unknown as Window & typeof globalThis;
const g = globalThis as unknown as Record<string, unknown>;
for (const key of [
  'window', 'document', 'navigator', 'HTMLElement', 'HTMLInputElement', 'Element', 'Node',
  'Event', 'MouseEvent', 'localStorage', 'getComputedStyle',
  'requestAnimationFrame', 'cancelAnimationFrame', 'history', 'location',
]) {
  Object.defineProperty(g, key, {
    value: (win as unknown as Record<string, unknown>)[key],
    configurable: true,
    writable: true,
  });
}
Object.defineProperty(g, 'IS_REACT_ACT_ENVIRONMENT', { value: true, configurable: true, writable: true });
win.localStorage.setItem('marketak.vendor.locale', 'en');

const { act, createElement } = await import('react');
const { createRoot } = await import('react-dom/client');
const { LocaleProvider } = await import('../src/i18n/index.tsx');
const { useSettlements } = await import('../src/features/admin-settlements/presentation/useSettlements.ts');
const { settlementsRepository } = await import('../src/features/admin-settlements/data/index.ts');
const { AccountStatementList } = await import(
  '../src/features/admin-settlements/presentation/components/AccountStatementList.tsx'
);
const { renderScreen } = await import('./harness/render.ts');
const { cairoToday } = await import('../src/features/orders/domain/history.ts');

/** The Cairo day the fixture seeds its history around: yesterday, from the same
 *  clock the fixture reads. The test used to name a fixed day, which is only
 *  yesterday on one date, and then counted rows on it, which is only one before
 *  02:24 Cairo: ago(1.1) is 26h24m back, so it shares yesterday with ago(1) for
 *  the rest of the day. Both are the fixture's business, not this test's. */
const DAY = cairoToday(Date.now() - 86_400_000);
type State = ReturnType<typeof useSettlements>;
type StatementArgs = Parameters<typeof settlementsRepository.statement>;

/** Every statement read the hook made, as the repository received it. */
const reads: StatementArgs[] = [];
const realStatement = settlementsRepository.statement.bind(settlementsRepository);
(settlementsRepository as { statement: unknown }).statement = (...args: StatementArgs) => {
  reads.push(args);
  return realStatement(...args);
};

let latest: State | null = null;
function Probe() {
  latest = useSettlements();
  return null;
}

async function settle(ms = 250) {
  await act(async () => {
    await new Promise((resolve) => setTimeout(resolve, ms));
  });
}

const host = win.document.createElement('div');
win.document.body.appendChild(host);
await act(async () => {
  createRoot(host).render(createElement(LocaleProvider as never, { initialLocale: 'en', children: createElement(Probe) }));
});
await settle();

const state = () => {
  assert.ok(latest, 'the hook rendered');
  return latest as State;
};

test('the statement is read for the whole history until a day is picked', async () => {
  reads.length = 0;
  // r2 is the demo's first rider account; the fixture's ids are the riders' own
  await act(async () => state().select('r2'));
  await settle();
  assert.equal(reads.length, 1, 'one read for the account');
  assert.deepEqual([reads[0][4], reads[0][5]], [null, null], 'no window on the first read');
});

test('picking a day reads that day in the same tick, not the day before', async () => {
  reads.length = 0;
  await act(async () => state().setDay('2026-12-05'));
  await settle();
  assert.equal(reads.length, 1, 'the pick reads again');
  assert.deepEqual([reads[0][4], reads[0][5]], ['2026-12-05', '2026-12-05'], 'the read carries the day just picked');
  assert.equal(state().day, '2026-12-05');
  assert.notEqual(state().statement?.movementPiasters, null, 'a day brings its own movement');
});

test('clearing the day reads the whole history again', async () => {
  reads.length = 0;
  await act(async () => state().setDay(''));
  await settle();
  assert.equal(reads.length, 1, 'the clear reads again');
  assert.deepEqual([reads[0][4], reads[0][5]], [null, null], 'no window after the clear');
  assert.equal(state().statement?.movementPiasters, null, 'no movement over the whole history');
});

test('moving to another account drops the day instead of carrying it over', async () => {
  await act(async () => state().setDay('2026-12-05'));
  await settle();
  reads.length = 0;
  await act(async () => state().select('r2'));
  await settle();
  assert.equal(state().day, '', 'the new account starts on all days');
  assert.deepEqual([reads[0][4], reads[0][5]], [null, null], 'and is read without a window');
});

test('a slow read that a newer pick replaced never lands on the screen', async () => {
  // the first read answers late; the pick that replaced it answers at once, so
  // without the generation guard the older answer overwrites the newer one
  const real = settlementsRepository.statement.bind(settlementsRepository);
  let seen = 0;
  (settlementsRepository as { statement: unknown }).statement = async (...args: StatementArgs) => {
    reads.push(args);
    seen += 1;
    const slow = seen === 1;
    const page = await real(...args);
    if (slow) await new Promise((resolve) => setTimeout(resolve, 300));
    return page;
  };
  try {
    await act(async () => state().setDay(''));
    await settle();
    reads.length = 0;
    await act(async () => state().select('r3'));
    await act(async () => state().setDay(DAY));
    await settle(700);
    assert.equal(state().day, DAY);
    // What proves the guard is that the rows on screen are the day's own answer
    // and not the all-days answer that came back late. Compare the ids the
    // repository gives for each of the two windows, not a row count: the count
    // on any one day is the fixture's business and moves with the hour.
    const last = reads[reads.length - 1];
    assert.deepEqual([last[4], last[5]], [DAY, DAY], 'the last read is the day just picked');
    const dayRead = await real('rider', 'r3', last[2], null, DAY, DAY);
    const allRead = await real('rider', 'r3', last[2], null, null, null);
    assert.notDeepEqual(
      dayRead.rows.map((row) => row.id),
      allRead.rows.map((row) => row.id),
      'the two answers differ, so this can tell a stale one from the right one',
    );
    assert.deepEqual(
      state().statement?.rows.map((row) => row.id),
      dayRead.rows.map((row) => row.id),
      'the day the operator last picked is what is on screen',
    );
  } finally {
    (settlementsRepository as { statement: unknown }).statement = (...args: StatementArgs) => {
      reads.push(args);
      return real(...args);
    };
  }
});

/** The statement list with whatever state a case needs, rendered as a reader sees it. */
function stubState(over: Record<string, unknown>): State {
  return {
    day: '',
    statement: null,
    hasMoreRows: false,
    error: null,
    loadOlderFailed: false,
    setDay: () => {},
    loadOlder: async () => {},
    ...over,
  } as unknown as State;
}

const row = {
  id: 1,
  entryType: 'rider_earning',
  amountPiasters: 1800,
  note: '',
  at: '2026-12-05T09:00:00.000Z',
  orderCode: 'MK-1042',
};

test('a failed read says which of the two it was', () => {
  const whole = renderScreen(
    createElement(AccountStatementList as never, {
      state: stubState({ day: '', error: { kind: 'unknown' } }),
    }),
    'en',
  );
  assert.match(whole, /Could not read the account history/);
  const oneDay = renderScreen(
    createElement(AccountStatementList as never, {
      state: stubState({ day: '2026-12-05', error: { kind: 'unknown' } }),
    }),
    'en',
  );
  assert.match(oneDay, /Could not read that day/);
  assert.doesNotMatch(oneDay, /account history/);
});

test('the picked day is named in words beside the total, in both languages', () => {
  const statement = { balancePiasters: 48500, movementPiasters: 1800, hasMore: false, rows: [row] };
  const en = renderScreen(
    createElement(AccountStatementList as never, { state: stubState({ day: '2026-12-05', statement }) }),
    'en',
  );
  assert.match(en, /Day total \(all entries\)/);
  assert.match(en, /5 Dec 2026/);
  const ar = renderScreen(
    createElement(AccountStatementList as never, { state: stubState({ day: '2026-12-05', statement }) }),
    'ar',
  );
  assert.match(ar, /5 \u062f\u064a\u0633\u0645\u0628\u0631 2026/);
});

test('an empty day names the day it is empty of', () => {
  const statement = { balancePiasters: 48500, movementPiasters: 0, hasMore: false, rows: [] };
  const en = renderScreen(
    createElement(AccountStatementList as never, { state: stubState({ day: '2026-12-05', statement }) }),
    'en',
  );
  assert.match(en, /No entries on 5 Dec 2026\./);
  const ar = renderScreen(
    createElement(AccountStatementList as never, { state: stubState({ day: '2026-12-05', statement }) }),
    'ar',
  );
  assert.match(ar, /\u0645\u0641\u064a\u0634 \u062d\u0631\u0643\u0629 \u064a\u0648\u0645 5 \u062f\u064a\u0633\u0645\u0628\u0631 2026/);
});
