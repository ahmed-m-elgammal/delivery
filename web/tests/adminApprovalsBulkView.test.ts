// The bulk approve, rendered. Everything else about it is a pure function with
// its own test (menuApprovalsBulk.test.ts); this is the wiring those cannot
// reach - the tick on a row, the other store's row refusing one, select-all
// taking the rows on screen, and the call the bar makes.
//
// Same DOM harness as adminUiStates.test.ts: real jsdom, real hooks, real
// components, and the English locale from the URL.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const dom = new JSDOM('<!doctype html><html><body><div id="root"></div></body></html>', {
  url: 'http://localhost/admin/approvals/',
  pretendToBeVisual: true,
});
const win = dom.window as unknown as Window & typeof globalThis;
const g = globalThis as unknown as Record<string, unknown>;
for (const key of [
  'window', 'document', 'navigator', 'HTMLElement', 'HTMLInputElement', 'Element', 'Node',
  'Event', 'MouseEvent', 'KeyboardEvent', 'localStorage', 'getComputedStyle',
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

const { createElement } = await import('react');
const { act } = await import('react');
const { createRoot } = await import('react-dom/client');
const { LocaleProvider } = await import('../src/i18n/index.tsx');
const { ApprovalsView } = await import('../src/features/menu-approvals/presentation/components/ApprovalsView.tsx');

async function mount(element: ReturnType<typeof createElement>) {
  const host = win.document.createElement('div');
  win.document.body.appendChild(host);
  const root = createRoot(host);
  await act(async () => {
    root.render(createElement(LocaleProvider as never, { initialLocale: 'en', children: element }));
  });
  return { root, host };
}

const click = async (node: Element | undefined | null) => {
  assert.ok(node, 'nothing to click');
  await act(async () => {
    node.dispatchEvent(new win.MouseEvent('click', { bubbles: true }));
  });
};


async function type(input: HTMLInputElement, value: string) {
  const setter = Object.getOwnPropertyDescriptor(win.HTMLInputElement.prototype, 'value')?.set;
  await act(async () => {
    setter?.call(input, value);
    input.dispatchEvent(new win.Event('input', { bubbles: true }));
  });
}

const row = (id: string, name: string, vendorId: string, vendorName: string) => ({
  id,
  kind: 'new' as const,
  catalog: null,
  changes: [],
  renameTo: null,
  moveToCategory: null,
  archive: false,
  preparation: null,
  optionsProblem: null,
  vendorId,
  vendorName: { ar: vendorName, en: vendorName },
  name: { ar: name, en: name },
  category: { ar: 'أساسي', en: 'Mains' },
  variants: [],
  photoKey: null,
  submittedAt: '2026-12-07T08:00:00+02:00',
});

test('a bulk approve is one store at a time, and sends only what is ticked', async () => {
  const sent: Array<{ id: string; kind: string }> = [];
  const state = {
    loading: false,
    edits: [
      row('a1', 'Margherita pizza', 'v1', 'Pizza Corner'),
      row('a2', 'Fries', 'v1', 'Pizza Corner'),
      row('b1', 'Grilled chicken', 'v2', 'Abu Tarek'),
    ],
    busyId: null,
    error: null,
    bulkRunning: false,
    bulkOutcome: null,
    bulkProgress: null,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
    approveMany: async (plan: { targets: Array<{ id: string; kind: string }> }) => {
      sent.push(...plan.targets);
    },
    cancelBulk: () => {},
    clearBulkOutcome: () => {},
  } as never;

  const { root, host } = await mount(createElement(ApprovalsView as never, { state }));
  try {
    const boxes = [...host.querySelectorAll('input[type="checkbox"]')] as HTMLInputElement[];
    assert.equal(boxes.length, 3, 'every row should carry a tick');

    await click(boxes[0]);
    assert.equal(boxes[0]?.checked, true, 'the tick did not take');
    assert.equal(boxes[2]?.disabled, true, 'a row from another store could be ticked');
    assert.match(host.textContent ?? '', /1 of 2 selected/);

    const selectAll = [...host.querySelectorAll('button')].find((button) =>
      /Select all/.test(button.textContent ?? ''),
    );
    await click(selectAll);
    assert.match(host.textContent ?? '', /2 of 2 selected/, 'select all did not take that store\'s rows');

    const approve = [...host.querySelectorAll('button')].find((button) =>
      /Approve selected/.test(button.textContent ?? ''),
    );
    await click(approve);
    assert.deepEqual(
      sent.map((target) => target.id),
      ['a1', 'a2'],
      'the approve did not send exactly the ticked rows of one store',
    );
  } finally {
    await act(async () => root.unmount());
  }
});

test('with nothing ticked the bar still counts the rows on screen and offers select all', async () => {
  // QA found this by using it: after a run the ticks are gone, and the bar said
  // "0 of 0 selected" over rows still on the screen, with select all disabled -
  // so the obvious next action, select the rest, was dead.
  const state = {
    loading: false,
    edits: [row('a1', 'Margherita pizza', 'v1', 'Pizza Corner'), row('a2', 'Fries', 'v1', 'Pizza Corner')],
    busyId: null,
    error: null,
    bulkRunning: false,
    // a finished run: this is the state QA was looking at, where the bar stays on
    // screen after the ticks are gone
    bulkOutcome: { approved: ['a3'], failed: [], skipped: [], notSent: [] },
    bulkProgress: null,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
    approveMany: async () => {},
    cancelBulk: () => {},
    clearBulkOutcome: () => {},
  } as never;

  const { root, host } = await mount(createElement(ApprovalsView as never, { state }));
  try {
    // before the first tick: the count is the rows on screen, and select all works
    assert.match(host.textContent ?? '', /0 of 2 selected/, 'the bar did not count the rows on screen');
    const boxes = [...host.querySelectorAll('input[type="checkbox"]')] as HTMLInputElement[];
    await click(boxes[0]);
    assert.match(host.textContent ?? '', /1 of 2 selected/);
    // untick it: the ticks are gone, the rows are not
    await click(boxes[0]);
    assert.match(host.textContent ?? '', /0 of 2 selected/, 'the bar forgot the rows it is showing');
    const selectAll = [...host.querySelectorAll('button')].find((button) =>
      /Select all/.test(button.textContent ?? ''),
    ) as HTMLButtonElement | undefined;
    assert.ok(selectAll, 'the bar offers no select all');
    assert.equal(selectAll.disabled, false, 'select all is dead while there are rows to select');
  } finally {
    await act(async () => root.unmount());
  }
});

test('changing the store chip clears the selection, and nothing from the old store can be sent', async () => {
  // QA pressed this on the demo build: a tick in Abu Tarek, then the pharmacy's
  // chip, and Approve sent a row that was not on the screen. A tick that names a
  // row you can no longer see must not survive the chip change.
  const sent: Array<{ id: string; kind: string }> = [];
  const state = {
    loading: false,
    edits: [
      row('a1', 'Beef shawarma', 'v1', 'Abu Tarek'),
      row('a2', 'Grilled chicken', 'v1', 'Abu Tarek'),
      row('p1', 'Paracetamol 500mg', 'v2', 'Al Noor Pharmacy'),
    ],
    busyId: null,
    error: null,
    bulkRunning: false,
    bulkOutcome: null,
    bulkProgress: null,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
    approveMany: async (plan: { targets: Array<{ id: string; kind: string }> }) => {
      sent.push(...plan.targets);
    },
    cancelBulk: () => {},
    clearBulkOutcome: () => {},
  } as never;

  const { root, host } = await mount(createElement(ApprovalsView as never, { state }));
  try {
    const boxes = [...host.querySelectorAll('input[type="checkbox"]')] as HTMLInputElement[];
    await click(boxes[0]);
    assert.match(host.textContent ?? '', /1 of 2 selected/);

    const pharmacyChip = [...host.querySelectorAll('button')].find((button) =>
      /Al Noor Pharmacy/.test(button.textContent ?? ''),
    );
    await click(pharmacyChip);
    assert.match(host.textContent ?? '', /0 of 1 selected/, 'the old tick survived the chip change');
    const approve = [...host.querySelectorAll('button')].find((button) =>
      /Approve selected/.test(button.textContent ?? ''),
    ) as HTMLButtonElement | undefined;
    assert.equal(approve?.disabled, true, 'approve was live with nothing ticked in this store');
    assert.deepEqual(sent, [], 'something was sent after the chip change');
  } finally {
    await act(async () => root.unmount());
  }
});

test('a search that hides a ticked row says so, and cannot send it', async () => {
  const sent: Array<{ id: string; kind: string }> = [];
  const state = {
    loading: false,
    edits: [row('a1', 'Beef shawarma', 'v1', 'Abu Tarek'), row('a2', 'Grilled chicken', 'v1', 'Abu Tarek')],
    busyId: null,
    error: null,
    bulkRunning: false,
    bulkOutcome: null,
    bulkProgress: null,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
    approveMany: async (plan: { targets: Array<{ id: string; kind: string }> }) => {
      sent.push(...plan.targets);
    },
    cancelBulk: () => {},
    clearBulkOutcome: () => {},
  } as never;

  const { root, host } = await mount(createElement(ApprovalsView as never, { state }));
  try {
    const boxes = [...host.querySelectorAll('input[type="checkbox"]')] as HTMLInputElement[];
    await click(boxes[0]);
    assert.match(host.textContent ?? '', /1 of 2 selected/);

    const input = host.querySelector('input[type="search"]') as HTMLInputElement;
    await type(input, 'grilled');
    // the ticked row is out of sight: it is not selected, it is not sent, and the
    // screen says so rather than leaving it armed
    assert.match(host.textContent ?? '', /1 ticked row is not shown here/);
    const approve = [...host.querySelectorAll('button')].find((button) =>
      /Approve selected/.test(button.textContent ?? ''),
    ) as HTMLButtonElement | undefined;
    assert.equal(approve?.disabled, true, 'approve was live with only a hidden row ticked');
    assert.deepEqual(sent, []);
  } finally {
    await act(async () => root.unmount());
  }
});

test('a state with no outcome at all renders rather than blanking the screen', async () => {
  // the approval screens that build a state object by hand leave bulkOutcome out,
  // and the bar read through it: three tests died on "reading 'failed'". Undefined
  // is "no run yet", the same as null.
  const state = {
    loading: false,
    edits: [row('a1', 'Beef shawarma', 'v1', 'Abu Tarek')],
    busyId: null,
    error: null,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
  } as never;
  const { root, host } = await mount(createElement(ApprovalsView as never, { state }));
  try {
    assert.match(host.textContent ?? '', /Beef shawarma/, 'the queue did not render');
    // the bar's callouts are the only role="status" on this screen; the stat tiles
    // say "Cannot be approved" in ordinary text, so the whole page is the wrong
    // place to look for the word
    const announced = [...host.querySelectorAll('[role="status"]')].map((node) => node.textContent ?? '');
    assert.equal(
      announced.some((text) => /approved/.test(text)),
      false,
      'a run that never happened was reported',
    );
  } finally {
    await act(async () => root.unmount());
  }
});

test('select all is off, with a reason, when the rows on screen are more than one store', async () => {
  // a bulk approve is one store's decision, so a select-all over two stores could
  // only ever be refused. The button says why instead of failing when pressed.
  const state = {
    loading: false,
    edits: [row('a1', 'Beef shawarma', 'v1', 'Abu Tarek'), row('p1', 'Paracetamol', 'v2', 'Al Noor Pharmacy')],
    busyId: null,
    error: null,
    bulkRunning: false,
    bulkOutcome: null,
    bulkProgress: null,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
    approveMany: async () => {},
    cancelBulk: () => {},
    clearBulkOutcome: () => {},
  } as never;

  const { root, host } = await mount(createElement(ApprovalsView as never, { state }));
  try {
    const selectAll = [...host.querySelectorAll('button')].find((button) =>
      /Select all/.test(button.textContent ?? ''),
    ) as HTMLButtonElement | undefined;
    assert.ok(selectAll, 'the bar offers no select all');
    assert.equal(selectAll.disabled, true, 'select all was live across two stores');
    assert.match(host.textContent ?? '', /Pick a store to select all/, 'the control does not say why');

    // and with one store chosen it comes back
    const pharmacyChip = [...host.querySelectorAll('button')].find((button) =>
      /Al Noor Pharmacy/.test(button.textContent ?? ''),
    );
    await click(pharmacyChip);
    const after = [...host.querySelectorAll('button')].find((button) =>
      /Select all/.test(button.textContent ?? ''),
    ) as HTMLButtonElement | undefined;
    assert.equal(after?.disabled, false, 'select all stayed dead after picking a store');
  } finally {
    await act(async () => root.unmount());
  }
});
