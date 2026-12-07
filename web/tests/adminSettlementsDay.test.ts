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
  await act(async () => state().select('r1'));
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
