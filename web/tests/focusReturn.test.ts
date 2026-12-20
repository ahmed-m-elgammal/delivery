// An overlay that takes focus owes the keyboard user their place back.
//
// The a11y slice gave five sheets and menus a shared hook, and the hook is the
// part with the edge cases: a control that has gone, an overlay that unmounts
// while it is still open, and two openers nested one inside the other. Driven in
// a real DOM, because what is being tested is where the browser puts focus.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const dom = new JSDOM('<!doctype html><html lang="en" dir="ltr"><body><div id="root"></div></body></html>', {
  url: 'http://localhost/admin/board/',
  pretendToBeVisual: true,
});
const win = dom.window as unknown as Window & typeof globalThis;
const g = globalThis as unknown as Record<string, unknown>;
for (const key of ['window', 'document', 'navigator', 'HTMLElement', 'HTMLButtonElement', 'HTMLDivElement', 'Element', 'Node', 'Event', 'getComputedStyle', 'requestAnimationFrame', 'cancelAnimationFrame', 'location']) {
  Object.defineProperty(g, key, { value: (win as unknown as Record<string, unknown>)[key], configurable: true, writable: true });
}
Object.defineProperty(g, 'IS_REACT_ACT_ENVIRONMENT', { value: true, configurable: true, writable: true });

const { createElement, act } = await import('react');
const { createRoot } = await import('react-dom/client');
const { useFocusReturn } = await import('@/components/ui/use-focus-return');

/** Two overlays, one opened from inside the other, both driven by props. */
function Nested({ a, b }: { a: boolean; b: boolean }) {
  useFocusReturn(a);
  useFocusReturn(b);
  return createElement(
    'div',
    null,
    createElement('button', { id: 'open-a' }, 'open the first'),
    a
      ? createElement(
        'div',
        { id: 'panel-a', tabIndex: -1 },
        createElement('button', { id: 'open-b' }, 'open the second'),
        b ? createElement('div', { id: 'panel-b', tabIndex: -1 }) : null,
      )
      : null,
  );
}

/** An overlay that is mounted only while it is open, with its opener outside it. */
function Mounted() {
  useFocusReturn(true);
  return createElement('div', { id: 'panel', tabIndex: -1 });
}

function Shell({ mounted }: { mounted: boolean }) {
  return createElement(
    'div',
    null,
    createElement('button', { id: 'opener' }, 'open'),
    mounted ? createElement(Mounted) : null,
  );
}

let root: ReturnType<typeof createRoot> | null = null;

function start() {
  // the same container is reused by every case: unmount the previous tree first,
  // or React is handed a container that already holds a root
  if (root) act(() => root?.unmount());
  const host = win.document.getElementById('root') as HTMLElement;
  host.innerHTML = '';
  root = createRoot(host);
  return host;
}

function render(node: ReturnType<typeof createElement>) {
  act(() => root?.render(node));
}

function el(id: string): HTMLElement {
  return win.document.getElementById(id) as HTMLElement;
}

test('closing puts focus back on the control that opened it', () => {
  start();
  render(createElement(Nested, { a: false, b: false }));
  el('open-a').focus();
  render(createElement(Nested, { a: true, b: false }));
  el('panel-a').focus();
  assert.equal(win.document.activeElement?.id, 'panel-a');
  render(createElement(Nested, { a: false, b: false }));
  assert.equal(win.document.activeElement?.id, 'open-a');
});

test('an overlay that unmounts while open still hands focus back', () => {
  start();
  render(createElement(Shell, { mounted: false }));
  el('opener').focus();
  render(createElement(Shell, { mounted: true }));
  el('panel').focus();
  render(createElement(Shell, { mounted: false }));
  assert.equal(win.document.activeElement?.id, 'opener');
});

test('an opener that is gone by then leaves focus nowhere, and throws nothing', () => {
  start();
  render(createElement(Nested, { a: false, b: false }));
  el('open-a').focus();
  render(createElement(Nested, { a: true, b: false }));
  el('panel-a').focus();
  // the row that opened the sheet was removed while the sheet was open
  el('open-a').remove();
  assert.doesNotThrow(() => render(createElement(Nested, { a: false, b: false })));
  assert.notEqual(win.document.activeElement?.id, 'open-a');
});

test('two nested openers each get their own place back', () => {
  start();
  render(createElement(Nested, { a: false, b: false }));
  el('open-a').focus();
  render(createElement(Nested, { a: true, b: false }));
  el('panel-a').focus();
  el('open-b').focus();
  render(createElement(Nested, { a: true, b: true }));
  el('panel-b').focus();
  // the inner one closes first, to the control inside the outer overlay
  render(createElement(Nested, { a: true, b: false }));
  assert.equal(win.document.activeElement?.id, 'open-b');
  // and then the outer one, to where the whole thing started
  render(createElement(Nested, { a: false, b: false }));
  assert.equal(win.document.activeElement?.id, 'open-a');
});
