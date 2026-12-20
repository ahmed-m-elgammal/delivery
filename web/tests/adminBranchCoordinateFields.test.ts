// Typing a branch's coordinates, as the admin screen now allows (0235 screen).
//
// The screen used to take a point only from the map. It now takes it from two
// number fields as well, and the two must not disagree: a tap fills the fields,
// a valid pair moves the pin, and a save never stores a number the admin did
// not mean. Two things are easy to get wrong and are tested here without a
// database: what counts as a typed number, and that a bad entry is refused with
// a sentence instead of becoming a zero.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';
import {
  coordinateFailure,
  parseCoordinate,
  pointFromCoordinateText,
  splitCoordinatePair,
} from '../src/features/map/domain/pinInput.ts';

test('a typed decimal is a number, and anything else is not', () => {
  assert.equal(parseCoordinate('31.1219107'), 31.1219107);
  assert.equal(parseCoordinate('-33.5'), -33.5);
  assert.equal(parseCoordinate('+31'), 31);
  assert.equal(parseCoordinate('.5'), 0.5);
  assert.equal(parseCoordinate(' 31.1219 '), 31.1219);
  assert.equal(parseCoordinate(''), null);
  assert.equal(parseCoordinate('abc'), null);
  assert.equal(parseCoordinate('31.12.19'), null);
  assert.equal(parseCoordinate('31,12'), null);
  assert.equal(parseCoordinate('1e3'), null);
});

test('a pasted pair fills both fields instead of failing', () => {
  assert.deepEqual(splitCoordinatePair('31.1219107, 33.7188376'), { lat: '31.1219107', lon: '33.7188376' });
  assert.deepEqual(splitCoordinatePair('31.1219107 33.7188376'), { lat: '31.1219107', lon: '33.7188376' });
  // one number is one field, not a pair, and three parts are not a pair either
  assert.equal(splitCoordinatePair('31.1219107'), null);
  assert.equal(splitCoordinatePair('31.1, 33.7, 12'), null);
  assert.equal(splitCoordinatePair('31.1, abc'), null);
});

test('each field says why it cannot be used', () => {
  assert.equal(coordinateFailure('lat', ''), 'required');
  assert.equal(coordinateFailure('lat', 'abc'), 'notNumber');
  assert.equal(coordinateFailure('lat', '90.0001'), 'latRange');
  assert.equal(coordinateFailure('lon', '180.0001'), 'lonRange');
  assert.equal(coordinateFailure('lat', '-90'), null);
  assert.equal(coordinateFailure('lon', '180'), null);
});

test('only two usable numbers make a point', () => {
  assert.deepEqual(pointFromCoordinateText('31.1219107', '33.7188376'), { lat: 31.1219107, lon: 33.7188376 });
  assert.equal(pointFromCoordinateText('', '33.7188376'), null);
  assert.equal(pointFromCoordinateText('31.1219107', ''), null);
  assert.equal(pointFromCoordinateText('abc', '33.7188376'), null);
  assert.equal(pointFromCoordinateText('91', '33.7188376'), null);
  // the null island is what a device reports before it has a fix, not a shop
  assert.equal(pointFromCoordinateText('0', '0'), null);
});

// The fields and the pin, driven in a real DOM the way adminUiStates drives a
// screen: the real component, the real hook, the real dictionaries.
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
const { PinCoordinateFields } = await import('@/features/map/presentation/components/PinCoordinateFields');

/** The two fields plus what the screen would save, in one place to read. */
function Harness({ initial }: { initial: { lat: number; lon: number } | null }) {
  const state = usePinPicker(initial);
  return createElement(
    'div',
    null,
    createElement(PinCoordinateFields, { state }),
    createElement('output', { id: 'pin' }, state.pin ? `${state.pin.lat},${state.pin.lon}` : 'none'),
    createElement('output', { id: 'draft' }, state.draft ? `${state.draft.lat},${state.draft.lon}` : 'none'),
  );
}

let root: ReturnType<typeof createRoot> | null = null;
let mounted = 0;

function mount(initial: { lat: number; lon: number } | null, locale: 'en' | 'ar' = 'en') {
  const host = win.document.getElementById('root') as HTMLElement;
  // the provider stores the language it resolved, so the stored one is what the
  // screen reads on mount - set it here rather than trusting the prop alone
  win.localStorage.setItem('marketak.vendor.locale', locale);
  root ??= createRoot(host);
  mounted += 1;
  act(() => {
    root?.render(
      createElement(LocaleProvider, {
        key: mounted,
        initialLocale: locale,
        children: createElement(Harness, { initial }),
      }),
    );
  });
  const inputs = [...host.querySelectorAll('input')] as HTMLInputElement[];
  const read = (id: string) => (host.querySelector(`#${id}`) as HTMLElement).textContent;
  const type = (input: HTMLInputElement, value: string) => {
    const setter = Object.getOwnPropertyDescriptor(win.HTMLInputElement.prototype, 'value')?.set;
    act(() => {
      setter?.call(input, value);
      input.dispatchEvent(new win.Event('input', { bubbles: true }));
    });
  };
  return { host, inputs, read, type };
}

test('typing a pair into the latitude field fills both and moves the pin', () => {
  const screen = mount(null);
  screen.type(screen.inputs[0], '31.1219107, 33.7188376');
  assert.equal(screen.inputs[0].value, '31.1219107');
  assert.equal(screen.inputs[1].value, '33.7188376');
  assert.equal(screen.read('pin'), '31.1219107,33.7188376');
  assert.equal(screen.read('draft'), '31.1219107,33.7188376');
});

test('one number at a time is enough once both are typed', () => {
  const screen = mount(null);
  screen.type(screen.inputs[0], '31.1219107');
  // half a pair is not a point yet, so nothing could be saved
  assert.equal(screen.read('draft'), 'none');
  screen.type(screen.inputs[1], '33.7188376');
  assert.equal(screen.read('pin'), '31.1219107,33.7188376');
  assert.equal(screen.read('draft'), '31.1219107,33.7188376');
});

test('a point the screen already had fills both fields', () => {
  const screen = mount({ lat: 31.12191, lon: 33.71884 });
  assert.equal(screen.inputs[0].value, '31.12191');
  assert.equal(screen.inputs[1].value, '33.71884');
  assert.equal(screen.read('draft'), '31.12191,33.71884');
});

test('a non-number is refused with a sentence, never saved as zero', () => {
  const screen = mount({ lat: 31.12191, lon: 33.71884 });
  screen.type(screen.inputs[0], '31,12,9');
  // the pin stays where it was, and there is nothing to save
  assert.equal(screen.read('pin'), '31.12191,33.71884');
  assert.equal(screen.read('draft'), 'none');
  assert.match(screen.host.textContent ?? '', /not a number/i);
});

test('an out-of-range number is refused, and clearing a field leaves nothing to save', () => {
  const screen = mount({ lat: 31.12191, lon: 33.71884 });
  screen.type(screen.inputs[0], '91');
  assert.match(screen.host.textContent ?? '', /between -90 and 90/);
  assert.equal(screen.read('draft'), 'none');
  screen.type(screen.inputs[0], '31.12191');
  screen.type(screen.inputs[1], '');
  assert.equal(screen.read('draft'), 'none');
  assert.match(screen.host.textContent ?? '', /Type both numbers/i);
});

test('the fields are labelled in the language on screen', () => {
  const arabic = mount(null, 'ar');
  assert.match(arabic.host.textContent ?? '', /خط العرض/);
  assert.match(arabic.host.textContent ?? '', /خط الطول/);
});
