// The confirmation an admin reads after settling a shift. Settling drops the
// shift from the row, so a line drawn inside the shift block disappears on the
// very answer it is meant to confirm. This drives the real hook and the real
// view in a DOM: settle a rider's shift, then look at what is on the screen.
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
const { SettlementsView } = await import(
  '../src/features/admin-settlements/presentation/components/SettlementsView.tsx'
);
const { textOf } = await import('./harness/render.ts');

type State = ReturnType<typeof useSettlements>;
let latest: State | null = null;

function Screen() {
  latest = useSettlements();
  return createElement(SettlementsView, { state: latest });
}

const host = win.document.createElement('div');
win.document.body.appendChild(host);
await act(async () => {
  createRoot(host).render(
    createElement(LocaleProvider as never, { initialLocale: 'en', children: createElement(Screen) }),
  );
});

const settle = async (ms = 250) => {
  await act(async () => {
    await new Promise((resolve) => setTimeout(resolve, ms));
  });
};
await settle();
const state = () => {
  assert.ok(latest, 'the screen rendered');
  return latest as State;
};
const screen = () => textOf(host.innerHTML);

test('a settled shift is confirmed on screen after the row loses its shift', async () => {
  // r2 is the demo's first rider: a running shift with a net to hand in
  await act(async () => state().select('r2'));
  await settle();
  assert.ok(state().selected?.shift, 'the row carries the shift before it is settled');

  await act(async () => state().settleShift());
  await settle();

  assert.ok(state().shiftSettled, 'the settlement answered');
  // the row no longer carries the shift: this is what made the old line vanish
  assert.equal(state().selected?.shift, null, 'the settled shift left the row');
  // and the admin is told, with the figure that was settled
  assert.match(screen(), /Shift settled: 255 EGP/, 'the confirmation is on the screen, with the amount');

  // the line takes itself down after a while, so it does not sit over the next
  // settlement; a new selection clears it at once
  await act(async () => state().select(null));
  await settle();
  assert.equal(state().shiftSettled, null, 'moving away clears it');
});
