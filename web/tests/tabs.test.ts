// The tab row claims role="tablist", so it has to behave like one: a single tab
// stop, the arrows and Home/End moving selection and focus, aria-selected on
// the active tab, and aria-controls pointing at a panel that is really there.
// Driven against the component in a real DOM, the way adminUiStates drives the
// screens.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const dom = new JSDOM('<!doctype html><html lang="en" dir="ltr"><body><div id="root"></div></body></html>', {
  url: 'http://localhost/admin/settlements/',
  pretendToBeVisual: true,
});
const win = dom.window as unknown as Window & typeof globalThis;
const g = globalThis as unknown as Record<string, unknown>;
for (const key of [
  'window', 'document', 'navigator', 'HTMLElement', 'HTMLButtonElement', 'Element', 'Node',
  'Event', 'MouseEvent', 'KeyboardEvent', 'getComputedStyle', 'requestAnimationFrame',
  'cancelAnimationFrame', 'history', 'location',
]) {
  Object.defineProperty(g, key, {
    value: (win as unknown as Record<string, unknown>)[key],
    configurable: true,
    writable: true,
  });
}
Object.defineProperty(g, 'IS_REACT_ACT_ENVIRONMENT', { value: true, configurable: true, writable: true });

const { createElement, useState, act } = await import('react');
const { createRoot } = await import('react-dom/client');
const { Tabs, panelId, tabId } = await import('../src/components/ui/Tabs.tsx');

const ITEMS = [
  { key: 'riders', label: 'Riders' },
  { key: 'vendors', label: 'Vendors' },
  { key: 'marketak', label: 'Marketak' },
];

/** The row and its panel, wired the way a screen wires them. */
function Harness({ dir }: { dir: 'ltr' | 'rtl' }) {
  const [active, setActive] = useState('riders');
  return createElement(
    'div',
    { dir },
    createElement(Tabs, {
      idBase: 'probe',
      label: 'Account type',
      items: ITEMS,
      activeKey: active,
      onSelect: setActive,
    }),
    createElement(
      'div',
      { role: 'tabpanel', id: panelId('probe', active), 'aria-labelledby': tabId('probe', active) },
      `panel ${active}`,
    ),
  );
}

function mount(dir: 'ltr' | 'rtl' = 'ltr') {
  const host = document.getElementById('root') as HTMLElement;
  const root = createRoot(host);
  act(() => {
    root.render(createElement(Harness, { dir }));
  });
  const tabs = () => [...host.querySelectorAll('[role="tab"]')] as HTMLButtonElement[];
  return { host, root, tabs };
}

function press(el: Element, key: string) {
  act(() => {
    el.dispatchEvent(new win.KeyboardEvent('keydown', { key, bubbles: true }));
  });
}

test('one tab stop: only the active tab is in the tab order', () => {
  const { root, tabs } = mount();
  const stops = tabs().filter((tab) => tab.tabIndex === 0);
  assert.equal(stops.length, 1, 'exactly one tab is reachable with Tab');
  assert.equal(stops[0]?.textContent, 'Riders');
  assert.deepEqual(
    tabs().map((tab) => tab.tabIndex),
    [0, -1, -1],
    'the rest are out of the tab order',
  );
  act(() => root.unmount());
});

test('the arrows and Home/End move selection and focus together', () => {
  const { root, tabs } = mount();
  const first = tabs()[0] as HTMLButtonElement;
  act(() => first.focus());

  press(first, 'ArrowRight');
  assert.equal(document.activeElement?.textContent, 'Vendors', 'focus follows the arrow');
  assert.equal(tabs()[1]?.getAttribute('aria-selected'), 'true', 'and the selection follows it');
  assert.equal(tabs()[0]?.getAttribute('aria-selected'), 'false');

  press(document.activeElement as Element, 'ArrowRight');
  assert.equal(document.activeElement?.textContent, 'Marketak');

  // off the end wraps to the start rather than dead-ending
  press(document.activeElement as Element, 'ArrowRight');
  assert.equal(document.activeElement?.textContent, 'Riders');

  press(document.activeElement as Element, 'End');
  assert.equal(document.activeElement?.textContent, 'Marketak', 'End is the last tab');
  press(document.activeElement as Element, 'Home');
  assert.equal(document.activeElement?.textContent, 'Riders', 'Home is the first tab');
  act(() => root.unmount());
});

test('in Arabic the right arrow moves backwards along the row', () => {
  const { root, tabs } = mount('rtl');
  const first = tabs()[0] as HTMLButtonElement;
  act(() => first.focus());
  press(first, 'ArrowRight');
  assert.equal(document.activeElement?.textContent, 'Marketak', 'right means previous in RTL');
  press(document.activeElement as Element, 'ArrowLeft');
  assert.equal(document.activeElement?.textContent, 'Riders');
  act(() => root.unmount());
});

test('aria-controls resolves to the panel the row is showing', () => {
  const { root, host, tabs } = mount();
  const selected = tabs().find((tab) => tab.getAttribute('aria-selected') === 'true');
  assert.ok(selected, 'a tab is selected');
  const controls = selected.getAttribute('aria-controls');
  assert.ok(controls, 'the active tab names its panel');
  const panel = host.querySelector(`[role="tabpanel"]`);
  assert.ok(panel, 'the panel is on the page');
  assert.equal(panel.id, controls, 'and it is the one the tab controls');
  assert.equal(panel.getAttribute('aria-labelledby'), selected.id, 'the panel names its tab');
  act(() => root.unmount());
});
