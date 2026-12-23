import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';
import {
  ADMIN_COMPACT_AT,
  ADMIN_NAV,
  ADMIN_PRIMARY_KEYS,
  VENDOR_COMPACT_AT,
  VENDOR_NAV,
  VENDOR_PRIMARY_KEYS,
  navHref,
  splitNav,
} from '../src/components/ui/nav-model.ts';
import { arShell } from '../src/i18n/ar-shell.ts';
import { enShell } from '../src/i18n/en-shell.ts';

const css = readFileSync(
  new URL('../src/components/ui/app-shell.module.css', import.meta.url),
  'utf8',
);

/** The declarations of the first rule that mentions this selector, comma lists included. */
function ruleBody(selector: string): string {
  const start = css.indexOf(selector);
  assert.notEqual(start, -1, `${selector} has no rule`);
  const brace = css.indexOf('{', start);
  assert.notEqual(brace, -1, `${selector} has no block`);
  return css.slice(start, css.indexOf('}', brace));
}

test('the vendor menu keeps all nine destinations and unique keys', () => {
  assert.equal(VENDOR_NAV.length, 9);
  const keys = VENDOR_NAV.map((item) => item.key);
  assert.equal(new Set(keys).size, keys.length, 'duplicate nav key');
  for (const item of VENDOR_NAV) {
    assert.ok(item.href, `${item.key} needs an href`);
  }
});

test('the admin menu keeps all twenty-one destinations and unique keys', () => {
  assert.equal(ADMIN_NAV.length, 21);
  const keys = ADMIN_NAV.map((item) => item.key);
  assert.equal(new Set(keys).size, keys.length, 'duplicate nav key');
});

test('each role has exactly four bottom tabs, and they exist in its menu', () => {
  assert.deepEqual([...VENDOR_PRIMARY_KEYS], ['orders', 'menu', 'hours', 'payouts']);
  assert.deepEqual([...ADMIN_PRIMARY_KEYS], ['overview', 'board', 'orders', 'vendors']);
  for (const keys of [
    [VENDOR_NAV, VENDOR_PRIMARY_KEYS] as const,
    [ADMIN_NAV, ADMIN_PRIMARY_KEYS] as const,
  ]) {
    const [items, primary] = keys;
    assert.equal(primary.length, 4);
    const known = new Set(items.map((item) => item.key));
    for (const key of primary) {
      assert.ok(known.has(key), `${key} is not in the menu`);
    }
  }
});

test('the tabs keep the order the role uses them, the drawer keeps sidebar order', () => {
  const { primary, rest } = splitNav(VENDOR_NAV, VENDOR_PRIMARY_KEYS);
  assert.deepEqual(
    primary.map((item) => item.key),
    ['orders', 'menu', 'hours', 'payouts'],
  );
  assert.deepEqual(
    rest.map((item) => item.key),
    ['promos', 'history', 'branch', 'branding', 'insights'],
  );
  assert.equal(primary.length + rest.length, VENDOR_NAV.length);
  for (const item of primary) {
    assert.ok(!rest.includes(item), `${item.key} is in both the tabs and the drawer`);
  }
});

test('a primary key that is not in the menu is ignored, not rendered empty', () => {
  const { primary, rest } = splitNav(ADMIN_NAV, ['board', 'nowhere']);
  assert.deepEqual(
    primary.map((item) => item.key),
    ['board'],
  );
  assert.equal(rest.length, ADMIN_NAV.length - 1);
});

// The dictionaries are split by feature to stay under the line limit, so the
// keys are collected the way scripts/check-i18n.mjs collects them.
const i18nDir = new URL('../src/i18n/', import.meta.url);
const dictFiles = readdirSync(i18nDir).filter((file) => /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file));

function keysIn(language: 'ar' | 'en'): Set<string> {
  const keys = new Set<string>();
  for (const file of dictFiles.filter((name) => name.startsWith(language))) {
    const text = readFileSync(new URL(file, i18nDir), 'utf8');
    // both quote styles are in use across the split dictionaries
    for (const match of text.matchAll(/^ {2}['"]([^'"]+)['"]:/gm)) keys.add(match[1]);
  }
  return keys;
}

/** Key to copy, for the languages, so a tab label can be measured. */
function valuesIn(language: 'ar' | 'en'): Map<string, string> {
  const values = new Map<string, string>();
  for (const file of dictFiles.filter((name) => name.startsWith(language))) {
    const text = readFileSync(new URL(file, i18nDir), 'utf8');
    for (const match of text.matchAll(/^ {2}['"]([^'"]+)['"]:\s*['"]([^'"]*)['"]/gm)) {
      values.set(match[1], match[2]);
    }
  }
  return values;
}

test('every bottom tab fits one line at 390', () => {
  const languages = { ar: valuesIn('ar'), en: valuesIn('en') };
  for (const [items, primary] of [
    [VENDOR_NAV, VENDOR_PRIMARY_KEYS] as const,
    [ADMIN_NAV, ADMIN_PRIMARY_KEYS] as const,
  ]) {
    for (const key of primary) {
      const item = items.find((entry) => entry.key === key);
      assert.ok(item, `${key} is not in the menu`);
      const labelKey = item.tabLabelKey ?? item.labelKey;
      for (const [language, values] of Object.entries(languages)) {
        const label = values.get(labelKey);
        assert.ok(label, `${labelKey} is missing in ${language}`);
        // five tabs at 390 leave about 78px each; past this the row goes uneven
        assert.ok(
          label.length <= 14,
          `${labelKey} is ${label.length} characters in ${language}, too long for a tab`,
        );
      }
    }
  }
});

test('every destination has its label in both dictionaries', () => {
  const arKeys = keysIn('ar');
  const enKeys = keysIn('en');
  for (const item of [...VENDOR_NAV, ...ADMIN_NAV]) {
    assert.ok(arKeys.has(item.labelKey), `${item.labelKey} is missing in Arabic`);
    assert.ok(enKeys.has(item.labelKey), `${item.labelKey} is missing in English`);
  }
});

test('the phone chrome strings ship in both languages', () => {
  assert.deepEqual(Object.keys(arShell).sort(), Object.keys(enShell).sort());
  for (const key of ['nav.openMenu', 'nav.closeMenu', 'nav.allScreens', 'nav.more']) {
    assert.ok(arShell[key], `${key} is missing in Arabic`);
    assert.ok(enShell[key], `${key} is missing in English`);
  }
});

test('below the vendor breakpoint the sidebar is replaced by top bar, tabs and drawer', () => {
  assert.ok(css.includes(`@media (max-width: ${VENDOR_COMPACT_AT}px)`));
  assert.ok(ruleBody('.shell[data-compact-at] > .sidebar').includes('display: none'));
  assert.ok(ruleBody('.shell[data-compact-at] > .topbar').includes('display: flex'));
  assert.ok(ruleBody('.shell[data-compact-at] > .tabs').includes('display: flex'));
  assert.ok(ruleBody('.shell[data-compact-at] > .drawer').includes('display: flex'));
});

test('the drawer sits on the reading edge and mirrors in Arabic', () => {
  const drawer = ruleBody('.shell[data-compact-at] > .drawer');
  assert.ok(drawer.includes('inset-inline-start: 0'));
  assert.ok(drawer.includes('translateX(-100%)'), 'closed drawer waits off the reading edge');
  assert.ok(!/\b(left|right)\s*:/.test(drawer), 'the drawer uses logical properties only');
  assert.ok(
    ruleBody(":global([dir='rtl']) .shell[data-compact-at] > .drawer").includes(
      'translateX(100%)',
    ),
    'in Arabic the closed drawer waits on the right',
  );
  assert.ok(
    ruleBody(".shell[data-compact-at] > .drawer[data-open='true']").includes(
      'translateX(0)',
    ),
  );
});

test('admin keeps its sidebar until 768, so the phone chrome starts lower for admin', () => {
  assert.ok(css.includes(`@media (min-width: ${ADMIN_COMPACT_AT}px) and (max-width: 899px)`));
  assert.ok(ruleBody(".shell[data-compact-at='768'] > .sidebar").includes('display: flex'));
  assert.ok(ruleBody(".shell[data-compact-at='768'] > .tabs").includes('display: none'));
  assert.ok(ADMIN_COMPACT_AT < VENDOR_COMPACT_AT);
});

test('the top bar carries the brand, not a second copy of the page heading', () => {
  assert.ok(ruleBody('.topbarBrand').includes('white-space: nowrap'));
  assert.ok(!css.includes('topbarTitle'), 'the screen name left the top bar');
});

test('tab labels wrap to two lines instead of truncating', () => {
  const label = ruleBody('.tabLabel');
  assert.ok(label.includes('white-space: normal'));
  assert.ok(!label.includes('text-overflow'), 'no ellipsis on a tab');
});

test('the rail scrolls on its own so the account footer stays pinned', () => {
  const nav = ruleBody('.nav');
  assert.ok(nav.includes('overflow-y: auto'), 'the rail needs its own scroll');
  assert.ok(nav.includes('min-height: 0'), 'without this the flex child never shrinks');
  assert.ok(ruleBody('.sidebar').includes('overflow: hidden'));
});

test('the tabs leave room for the phone home indicator', () => {
  assert.ok(ruleBody('.shell[data-compact-at] > .tabs').includes('env(safe-area-inset-bottom)'));
  assert.ok(ruleBody('.shell[data-compact-at]').includes('padding-block-end'));
});

test('a nav link carries the language and nothing else', () => {
  assert.equal(navHref('/admin/dispatch/', ''), '/admin/dispatch/', 'no language, no change');
  assert.equal(navHref('/admin/dispatch/', '?'), '/admin/dispatch/', 'a bare ? is not a language');
  assert.equal(navHref('/admin/dispatch/', '?lang=en'), '/admin/dispatch/?lang=en');
  assert.equal(navHref('/', '?lang=en'), '/?lang=en');
  assert.equal(navHref('/admin/dispatch/', '?lang=ar'), '/admin/dispatch/?lang=ar');
  assert.equal(
    navHref('/admin/dispatch/', '?status=late&lang=en'),
    '/admin/dispatch/?lang=en',
    'a filter on the screen the reader is on does not follow them to thirty-four destinations',
  );
  assert.equal(
    navHref('/admin/dispatch/', '?status=late'),
    '/admin/dispatch/',
    'a query with no language leaves the link alone',
  );
  assert.equal(
    navHref('/map-preview/?count=20', '?lang=en'),
    '/map-preview/?count=20&lang=en',
    'a destination that already has a query keeps its own',
  );
});

test('every nav surface links through the language-carrying helper, not a bare path', () => {
  const shell = readFileSync(
    new URL('../src/components/ui/NavShell.tsx', import.meta.url),
    'utf8',
  );
  assert.ok(!shell.includes('href={item.href}'), 'a bare href would drop the language');
  // the sidebar and the drawer share navLink, the bottom tabs have their own
  assert.equal(
    (shell.match(/navHref\(item\.href, search\)/g) ?? []).length,
    2,
    'both the shared nav link and the bottom tabs must carry the language',
  );
});

test('the nav is inert until the shell has read the address bar', () => {
  const shell = readFileSync(
    new URL('../src/components/ui/NavShell.tsx', import.meta.url),
    'utf8',
  );
  assert.equal(
    (shell.match(/inert=\{!ready\}/g) ?? []).length,
    3,
    'the sidebar, the drawer and the bottom tabs all wait for the same flag',
  );
  assert.ok(shell.includes('setReady(true)'), 'the flag has to flip once the query is read');
});
