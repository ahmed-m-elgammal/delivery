// The branch editor's link box: paste a Google Maps link, get the pin.
//
// The reading happens in a worker (workers/maps-link), so what is tested here is
// the screen's half: how an answer is read, and what the editor does with each
// kind of answer. The rule the screen must never break is that a refusal never
// becomes a point, and that a plus code is never shown as if it were exact.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';
import { readLinkAnswer } from '../src/features/map/domain/mapsLink.ts';

test('a point answer is a point, and says whether it is exact', () => {
  assert.deepEqual(readLinkAnswer(200, { lat: 31.1219107, lon: 33.7188376, approximate: false }), {
    point: { lat: 31.1219107, lon: 33.7188376 },
    approximate: false,
  });
  // a decoded plus code is a point too, but the screen must say "block, not door"
  const approx = readLinkAnswer(200, { lat: 31.1214, lon: 33.7183, approximate: true });
  assert.equal(typeof approx, 'object');
  if (typeof approx === 'object') assert.equal(approx.approximate, true);
});

test('a refusal stays a refusal, whatever else the body holds', () => {
  assert.equal(readLinkAnswer(422, { error: 'no_pin' }), 'no_pin');
  assert.equal(readLinkAnswer(422, { error: 'needs_reference' }), 'needs_reference');
  assert.equal(readLinkAnswer(422, { error: 'not_a_maps_link' }), 'not_a_maps_link');
  // an answer we do not recognise is a plain failure, never a point
  assert.equal(readLinkAnswer(422, { error: 'something_new' }), 'failed');
  assert.equal(readLinkAnswer(200, { lat: 'x', lon: 'y' }), 'failed');
  assert.equal(readLinkAnswer(500, null), 'failed');
});

// The editor itself, in a real DOM: the link field, the two numbers, and what
// each answer from the reader does to them.
const dom = new JSDOM('<!doctype html><html lang="en" dir="ltr"><body><div id="root"></div></body></html>', {
  url: 'http://localhost/admin/vendors/',
  pretendToBeVisual: true,
});
const win = dom.window as unknown as Window & typeof globalThis;
const g = globalThis as unknown as Record<string, unknown>;
for (const key of ['window', 'document', 'navigator', 'HTMLElement', 'HTMLInputElement', 'Element', 'Node', 'Event', 'localStorage', 'getComputedStyle', 'requestAnimationFrame', 'cancelAnimationFrame', 'location']) {
  Object.defineProperty(g, key, { value: (win as unknown as Record<string, unknown>)[key], configurable: true, writable: true });
}
Object.defineProperty(g, 'IS_REACT_ACT_ENVIRONMENT', { value: true, configurable: true, writable: true });

const { createElement, act } = await import('react');
const { createRoot } = await import('react-dom/client');
const { LocaleProvider } = await import('@/i18n');
const { usePinPicker } = await import('@/features/map/presentation/usePinPicker');
const { MapsLinkField } = await import('@/features/map/presentation/components/MapsLinkField');
const { PinCoordinateFields } = await import('@/features/map/presentation/components/PinCoordinateFields');

function Harness() {
  const state = usePinPicker(null);
  return createElement(
    'div',
    null,
    createElement(MapsLinkField, { state }),
    state.exactFromLink ? null : createElement(PinCoordinateFields, { state }),
    createElement('output', { id: 'pin' }, state.pin ? `${state.pin.lat},${state.pin.lon}` : 'none'),
    createElement('output', { id: 'exact' }, state.exactFromLink ? 'exact' : 'not-exact'),
  );
}

let root: ReturnType<typeof createRoot> | null = null;
let mounted = 0;

function mount() {
  const host = win.document.getElementById('root') as HTMLElement;
  win.localStorage.setItem('marketak.vendor.locale', 'en');
  root ??= createRoot(host);
  mounted += 1;
  act(() => {
    root?.render(createElement(LocaleProvider, { key: mounted, initialLocale: 'en', children: createElement(Harness) }));
  });
  const link = host.querySelector('input[inputmode="url"]') as HTMLInputElement;
  const numbers = () => host.querySelectorAll('input[inputmode="decimal"]').length;
  const read = (id: string) => (host.querySelector(`#${id}`) as HTMLElement).textContent;
  const type = (input: HTMLInputElement, value: string) => {
    const setter = Object.getOwnPropertyDescriptor(win.HTMLInputElement.prototype, 'value')?.set;
    act(() => {
      setter?.call(input, value);
      input.dispatchEvent(new win.Event('input', { bubbles: true }));
    });
  };
  const press = async () => {
    const button = [...host.querySelectorAll('button')].find((b) => b.textContent?.includes('Use this link')) as HTMLButtonElement;
    await act(async () => {
      button.click();
      await new Promise((resolve) => setTimeout(resolve, 0));
    });
  };
  return { host, link, numbers, read, type, press };
}

function answerWith(status: number, body: unknown) {
  // the reader rides on the dashboard's own Supabase door, so these two values
  // are all a build needs to have one
  process.env.NEXT_PUBLIC_SUPABASE_URL = 'https://project.supabase.test';
  process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY = 'publishable-key';
  (g as Record<string, unknown>).fetch = async () => ({
    status,
    json: async () => body,
  });
}

test('a link with exact coordinates fills the pin and takes the numbers away', async () => {
  answerWith(200, { lat: 31.1219107, lon: 33.7188376, approximate: false });
  const screen = mount();
  assert.equal(screen.numbers(), 2);
  screen.type(screen.link, 'https://maps.app.goo.gl/abc');
  await screen.press();
  assert.equal(screen.read('pin'), '31.1219107,33.7188376');
  assert.equal(screen.read('exact'), 'exact');
  assert.equal(screen.numbers(), 0);
});

test('a plus code fills the pin but keeps the numbers and says it is approximate', async () => {
  answerWith(200, { lat: 31.1214, lon: 33.7183, approximate: true });
  const screen = mount();
  screen.type(screen.link, 'https://maps.app.goo.gl/abc');
  await screen.press();
  assert.equal(screen.read('exact'), 'not-exact');
  assert.equal(screen.numbers(), 2);
  assert.match(screen.host.textContent ?? '', /block, not the exact spot/i);
});

test('a link with no pin says so and leaves the numbers as the way out', async () => {
  answerWith(422, { error: 'no_pin' });
  const screen = mount();
  screen.type(screen.link, 'https://maps.app.goo.gl/abc');
  await screen.press();
  assert.equal(screen.read('pin'), 'none');
  assert.equal(screen.numbers(), 2);
  assert.match(screen.host.textContent ?? '', /no pin in it/i);
});

test('a build with no reader says so rather than pretending', async () => {
  delete process.env.NEXT_PUBLIC_SUPABASE_URL;
  delete process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  const screen = mount();
  screen.type(screen.link, 'https://maps.app.goo.gl/abc');
  await screen.press();
  assert.match(screen.host.textContent ?? '', /no link reader set up/i);
  assert.equal(screen.numbers(), 2);
});
