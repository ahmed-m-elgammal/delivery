// Every literal translation key a screen asks for must exist in the
// dictionaries: t() falls back to the key itself, so a deleted or misspelled
// key ships as raw text like "admin.analytics.egp" on the page. That is how a
// money formatter survived deleting its own key.
//
// The keys come from the dictionary objects themselves, not from their source
// text: a key counts when a dictionary module exports it, whatever quote
// style, indentation or spread the file that declares it happens to use. A
// text scan here once reported 33 good keys as missing because they were
// written with double quotes in a namespace file.
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';

const dictionaryFiles = readdirSync('src/i18n').filter((file) =>
  /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file),
);

/** Every key the Arabic (or English) dictionary modules export, merged as the app merges them. */
async function dictionaryKeys(prefix: 'ar' | 'en'): Promise<Set<string>> {
  const keys = new Set<string>();
  for (const file of dictionaryFiles.filter((name) => name.startsWith(prefix))) {
    const module = (await import(new URL(`../src/i18n/${file}`, import.meta.url).href)) as Record<
      string,
      unknown
    >;
    for (const exported of Object.values(module)) {
      if (exported && typeof exported === 'object') {
        for (const key of Object.keys(exported)) keys.add(key);
      }
    }
  }
  return keys;
}

const arKeys = await dictionaryKeys('ar');
const enKeys = await dictionaryKeys('en');
const defined = new Set([...arKeys, ...enKeys]);

test('the dictionaries load', () => {
  assert.ok(arKeys.size > 1500, `expected the Arabic dictionary to load, found ${arKeys.size} keys`);
  assert.ok(enKeys.size > 1500, `expected the English dictionary to load, found ${enKeys.size} keys`);
});

test('both languages carry the same keys', () => {
  assert.deepEqual(
    [...arKeys].filter((key) => !enKeys.has(key)).sort(),
    [],
    'Arabic keys with no English string',
  );
  assert.deepEqual(
    [...enKeys].filter((key) => !arKeys.has(key)).sort(),
    [],
    'English keys with no Arabic string',
  );
});

const sources = readdirSync('src', { recursive: true, encoding: 'utf8' }).filter(
  (file) => /\.(ts|tsx)$/.test(file) && !file.startsWith('i18n'),
);

/** Keys built from a variable (`t(`rides.${code}`)`) are skipped: only literals can be checked. */
const used = new Map<string, Set<string>>();
for (const file of sources) {
  for (const match of readFileSync(`src/${file}`, 'utf8').matchAll(/\bt\(['"`]([a-zA-Z][\w.]*)['"`]/g)) {
    const key = match[1] as string;
    const files = used.get(key) ?? new Set<string>();
    files.add(file);
    used.set(key, files);
  }
}

test('every literal translation key a screen uses exists', () => {
  assert.ok(used.size > 200, `expected the scan to find keys, found ${used.size}`);
  const missing = [...used.entries()]
    .filter(([key]) => !defined.has(key))
    .map(([key, files]) => `${key} (${[...files].join(', ')})`);
  assert.deepEqual(missing, []);
});
