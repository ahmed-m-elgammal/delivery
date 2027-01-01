// Wave 1, the parts a static render cannot reach: the address bar is read by an
// effect, and the approvals search is component state. Both are driven here in a
// real DOM, with the real hooks and the real repositories.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const dom = new JSDOM('<!doctype html><html><body><div id="root"></div></body></html>', {
  url: 'http://localhost/admin/orders/',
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

// the provider resolves the locale from the URL and storage on mount, so the
// tests read English rather than the default
win.localStorage.setItem('marketak.vendor.locale', 'en');

const { createElement } = await import('react');
const { act } = await import('react');
const { createRoot } = await import('react-dom/client');
const { LocaleProvider } = await import('../src/i18n/index.tsx');
const { useAdminOrders } = await import('../src/features/admin-orders/presentation/useAdminOrders.ts');
const { adminOrdersRepository } = await import('../src/features/admin-orders/data/index.ts');
const { ApprovalsView } = await import('../src/features/menu-approvals/presentation/components/ApprovalsView.tsx');

type Query = Parameters<typeof adminOrdersRepository.page>[0];

/** Records what the list asks the repository for, then answers with the demo data. */
function watchReads() {
  const calls: Query[] = [];
  const real = adminOrdersRepository.page.bind(adminOrdersRepository);
  (adminOrdersRepository as { page: typeof adminOrdersRepository.page }).page = (query) => {
    calls.push(JSON.parse(JSON.stringify(query)) as Query);
    return real(query);
  };
  return { calls, stop: () => ((adminOrdersRepository as { page: unknown }).page = real) };
}

function goTo(search: string) {
  win.history.pushState({}, '', `/admin/orders/${search}`);
}

async function settle(ms = 600) {
  await act(async () => {
    await new Promise((resolve) => setTimeout(resolve, ms));
  });
}

let container: HTMLElement | null = null;
async function mount(element: ReturnType<typeof createElement>) {
  const host = win.document.createElement('div');
  win.document.body.appendChild(host);
  const root = createRoot(host);
  await act(async () => {
    root.render(createElement(LocaleProvider as never, { initialLocale: 'en', children: element }));
  });
  container = host;
  return { root, host };
}

function ordersState(host: HTMLElement) {
  const node = host.querySelector('[data-probe]');
  assert.ok(node, 'the probe did not render');
  return JSON.parse(node.textContent ?? '{}') as {
    status: string;
    statusCode: string | null;
    search: { from: string; to: string; fulfilment: string | null; query: string };
    rows: number;
    reversed: boolean;
    droppedStatus: boolean;
  };
}

function OrdersProbe() {
  const state = useAdminOrders();
  return createElement(
    'pre',
    { 'data-probe': 'true' },
    JSON.stringify({
      status: state.status,
      statusCode: state.statusCode,
      search: state.search,
      rows: state.rows.length,
      reversed: state.reversed,
      droppedStatus: state.droppedStatus,
    }),
  );
}

async function readOrdersAt(search: string) {
  goTo(search);
  const watch = watchReads();
  const { host } = await mount(createElement(OrdersProbe));
  await settle();
  return { ...watch, host };
}

// ------------------------------------------------------ the address bar

test('a link\'s filters are in the first read, so the list opens already narrowed', async () => {
  const { calls, stop, host } = await readOrdersAt('?from=2026-12-01&to=2026-12-01&status=delivered');
  try {
    assert.ok(calls.length >= 1, 'the list never asked the repository');
    const first = calls[0]!;
    assert.equal(first.search?.from, '2026-12-01');
    assert.equal(first.search?.to, '2026-12-01');
    assert.equal(first.statusCode, 'delivered');
    const state = ordersState(host);
    assert.equal(state.search.from, '2026-12-01');
    assert.equal(state.statusCode, 'delivered');
  } finally {
    stop();
  }
});

test('a status the system no longer knows is dropped, and the list asks again without it', async () => {
  const { calls, stop, host } = await readOrdersAt('?status=ghost');
  try {
    await settle();
    const state = ordersState(host);
    assert.equal(state.statusCode, null, 'the unknown status stuck as a filter');
    assert.equal(calls[calls.length - 1]!.statusCode, null, 'the last read still asked for the unknown status');
    assert.ok(state.rows > 0, 'the list is empty instead of showing every status');
  } finally {
    stop();
  }
});

test('a day that is not a date is dropped rather than emptying the list', async () => {
  const { calls, stop, host } = await readOrdersAt('?from=1%2F12%2F2026&to=yesterday');
  try {
    assert.equal(calls[0]!.search?.from, '');
    assert.equal(calls[0]!.search?.to, '');
    assert.ok(ordersState(host).rows > 0, 'the list went empty on an unreadable day');
  } finally {
    stop();
  }
});

test('a link with a part the screen could not read is reported, not swallowed', async () => {
  // The rule from the wave plan: a stale link narrows honestly, never by
  // quietly dropping a filter and showing the whole table as if it matched.
  const { stop, host } = await readOrdersAt('?from=1%2F12%2F2026');
  try {
    assert.equal(ordersState(host).droppedStatus, true, 'the unreadable day was dropped without a word');
  } finally {
    stop();
  }
});

test('an unknown delivery kind is reported too', async () => {
  const { stop, host } = await readOrdersAt('?fulfilment=drone');
  try {
    assert.equal(ordersState(host).droppedStatus, true, 'the unknown kind was dropped without a word');
  } finally {
    stop();
  }
});

test('a query longer than the server takes is cut to what it takes', async () => {
  const { calls, stop } = await readOrdersAt(`?q=${'x'.repeat(200)}`);
  try {
    assert.equal(calls[0]!.search?.query.length, 64);
  } finally {
    stop();
  }
});

test('a period that reads backwards from a link asks the server nothing and says why', async () => {
  const { calls, stop, host } = await readOrdersAt('?from=2026-12-05&to=2026-12-01');
  try {
    const state = ordersState(host);
    assert.equal(state.reversed, true);
    assert.equal(calls.length, 0, 'the server was asked for a period that ends before it starts');
  } finally {
    stop();
  }
});

// ------------------------------------------------------ approvals search

const edit = (id: string, name: string, vendor: string, category = 'Mains') => ({
  id,
  kind: 'new' as const,
  catalog: null,
  changes: [],
  renameTo: null,
  moveToCategory: null,
  archive: false,
  preparation: null,
  vendorId: 'v1',
  vendorName: { ar: vendor === 'Pizza Corner' ? 'بيتزا كورنر' : 'أبو طارق', en: vendor },
  name: { ar: name, en: name },
  category: { ar: category, en: category },
  variants: [],
  photoKey: null,
  submittedAt: '2026-12-07T08:00:00+02:00',
});

const EDITS = [
  edit('e1', 'Margherita pizza', 'Pizza Corner'),
  edit('e2', 'Grilled chicken', 'Abu Tarek'),
  edit('e3', 'Fries', 'Abu Tarek', 'Sides'),
];

const approvalsState = {
  loading: false,
  edits: EDITS,
  busyId: null,
  error: null,
  approve: async () => {},
  reject: async () => {},
  reload: async () => {},
} as never;

async function type(input: HTMLInputElement, value: string) {
  const setter = Object.getOwnPropertyDescriptor(win.HTMLInputElement.prototype, 'value')?.set;
  await act(async () => {
    setter?.call(input, value);
    input.dispatchEvent(new win.Event('input', { bubbles: true }));
  });
}

test('the approvals search narrows the queue, says when nothing matches, and clears', async () => {
  const { root, host } = await mount(createElement(ApprovalsView as never, { state: approvalsState }));
  try {
    const input = host.querySelector('input[type="search"]') as HTMLInputElement | null;
    assert.ok(input, 'the queue has no search field');
    assert.equal(host.querySelectorAll('tbody tr').length, 3, 'the whole queue should be on screen');

    await type(input, 'pizza');
    const shown = [...host.querySelectorAll('tbody tr')].map((row) => row.textContent ?? '');
    assert.equal(shown.length, 1, 'the search did not narrow the queue');
    assert.match(shown[0] ?? '', /Margherita/);

    await type(input, 'zzz nothing like this');
    assert.equal(host.querySelectorAll('tbody tr').length, 0);
    assert.match(host.textContent ?? '', /Nothing matches/);
    const clear = [...host.querySelectorAll('button')].find((button) => /Clear the search/.test(button.textContent ?? ''));
    assert.ok(clear, 'the no-match state offers no way back');

    await act(async () => {
      clear?.dispatchEvent(new win.MouseEvent('click', { bubbles: true }));
    });
    assert.equal(host.querySelectorAll('tbody tr').length, 3, 'clearing the search did not bring the queue back');
  } finally {
    await act(async () => root.unmount());
  }
});

test('a bulk approve is one store at a time, and sends only what is ticked', async () => {
  // The wiring the pure tests cannot reach: the tick, the disabled row of another
  // store, select-all taking the rows on screen, and the call the bar makes.
  const sent: Array<{ id: string; kind: string }> = [];
  const twoStores = {
    loading: false,
    edits: [
      { ...edit('a1', 'Margherita pizza', 'Pizza Corner'), vendorId: 'v1' },
      { ...edit('a2', 'Fries', 'Pizza Corner', 'Sides'), vendorId: 'v1' },
      { ...edit('b1', 'Grilled chicken', 'Abu Tarek'), vendorId: 'v2' },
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
  const { root, host } = await mount(createElement(ApprovalsView as never, { state: twoStores }));
  try {
    const boxes = [...host.querySelectorAll('input[type="checkbox"]')] as HTMLInputElement[];
    assert.equal(boxes.length, 3, 'every row should carry a tick');
    await act(async () => boxes[0]?.dispatchEvent(new win.MouseEvent('click', { bubbles: true })));
    assert.equal(boxes[0]?.checked, true, 'the tick did not take');
    assert.equal(boxes[2]?.disabled, true, 'a row from another store could be ticked');
    assert.match(host.textContent ?? '', /1 of 2 selected/);

    const selectAll = [...host.querySelectorAll('button')].find((button) =>
      /Select all/.test(button.textContent ?? ''),
    );
    assert.ok(selectAll, 'the bar offers no select all');
    await act(async () => selectAll?.dispatchEvent(new win.MouseEvent('click', { bubbles: true })));
    assert.match(host.textContent ?? '', /2 of 2 selected/, 'select all did not take the store\'s rows');

    const approve = [...host.querySelectorAll('button')].find((button) =>
      /Approve selected/.test(button.textContent ?? ''),
    );
    assert.ok(approve, 'the bar offers no approve');
    await act(async () => approve?.dispatchEvent(new win.MouseEvent('click', { bubbles: true })));
    assert.deepEqual(
      sent.map((target) => target.id),
      ['a1', 'a2'],
      'the approve did not send exactly the ticked rows of one store',
    );
  } finally {
    await act(async () => root.unmount());
  }
});

test('the approvals count stays the queue total while a search is on', async () => {
  // A count that reads as "waiting" must not become "0" just because the
  // search matched nothing: the queue is not empty, the filter is narrow.
  const { root, host } = await mount(createElement(ApprovalsView as never, { state: approvalsState }));
  try {
    const input = host.querySelector('input[type="search"]') as HTMLInputElement;
    await type(input, 'zzz nothing like this');
    const pill = host.querySelector('[class*="pill"], [class*="Pill"]');
    const text = (pill?.textContent ?? host.textContent ?? '').trim();
    assert.ok(/3/.test(text), `the count reads "${text}" while the queue holds 3`);
  } finally {
    await act(async () => root.unmount());
  }
});

test('a status code the system no longer has is reported as dropped', async () => {
  const { stop, host } = await readOrdersAt('?status=ghost');
  try {
    await settle();
    assert.equal(ordersState(host).droppedStatus, true, 'the unknown status was dropped without a word');
  } finally {
    stop();
  }
});

test('the approvals search finds the queue by store and by category, in either language', async () => {
  const { root, host } = await mount(createElement(ApprovalsView as never, { state: approvalsState }));
  try {
    const input = host.querySelector('input[type="search"]') as HTMLInputElement;
    await type(input, 'abu tarek');
    assert.equal(host.querySelectorAll('tbody tr').length, 2, 'a store search did not find its two items');
    await type(input, 'sides');
    assert.equal(host.querySelectorAll('tbody tr').length, 1, 'a category search did not find the one item');
    await type(input, 'بيتزا كورنر');
    assert.equal(host.querySelectorAll('tbody tr').length, 1, 'the Arabic store name does not match');
  } finally {
    await act(async () => root.unmount());
  }
});

test('the count survives the next page, which the server sends without one', async () => {
  // admin_orders_search answers the first page with a total and later pages
  // without one, so the list must keep the number it already has rather than
  // losing "5 of 42" the moment somebody loads more.
  const rows = (from: number) =>
    Array.from({ length: 5 }, (_, i) => ({ id: `o${from + i}`, code: `MK-${from + i}` })) as never[];
  const real = adminOrdersRepository.page.bind(adminOrdersRepository);
  (adminOrdersRepository as { page: typeof adminOrdersRepository.page }).page = (async (query: Query) =>
    query.cursor === null
      ? { rows: rows(0), nextCursor: 'c1', total: 42 }
      : { rows: rows(5), nextCursor: null, total: null }) as typeof adminOrdersRepository.page;
  function MoreProbe() {
    const state = useAdminOrders();
    return createElement(
      'div',
      null,
      createElement('pre', { 'data-probe': 'true' }, JSON.stringify({ rows: state.rows.length, total: state.total })),
      createElement('button', { onClick: state.loadMore, type: 'button' }, 'more'),
    );
  }
  goTo('');
  const { root, host } = await mount(createElement(MoreProbe));
  try {
    await settle();
    const before = JSON.parse(host.querySelector('[data-probe]')!.textContent ?? '{}');
    assert.deepEqual(before, { rows: 5, total: 42 }, 'the first page did not carry its count');
    const button = host.querySelector('button') as HTMLButtonElement;
    await act(async () => {
      button.click();
    });
    await settle();
    const after = JSON.parse(host.querySelector('[data-probe]')!.textContent ?? '{}');
    assert.deepEqual(after, { rows: 10, total: 42 }, 'loading more lost the count');
  } finally {
    (adminOrdersRepository as { page: typeof adminOrdersRepository.page }).page = real;
    await act(async () => root.unmount());
  }
});
