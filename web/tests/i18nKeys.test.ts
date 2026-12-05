// Every literal translation key a screen asks for must exist in the
// dictionaries: t() falls back to the key itself, so a deleted or misspelled
// key ships as raw text like "admin.analytics.egp" on the page. That is how a
// money formatter survived deleting its own key.
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';

const dictionaryFiles = readdirSync('src/i18n').filter((file) =>
  /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file),
);

const defined = new Set(
  dictionaryFiles.flatMap((file) =>
    [...readFileSync(`src/i18n/${file}`, 'utf8').matchAll(/^ {2}["']([^"']+)["']:/gm)].map(
      (match) => match[1] as string,
    ),
  ),
);

const sources = readdirSync('src', { recursive: true, encoding: 'utf8' }).filter(
  (file) => /\.(ts|tsx)$/.test(file) && !file.startsWith('i18n/'),
);

/** Keys built from a variable (`t(`rides.${code}`)`) are skipped: only literals can be checked. */
const used = new Map<string, Set<string>>();
for (const file of sources) {
  for (const match of readFileSync(`src/${file}`, 'utf8').matchAll(/\bt\(['"]([a-zA-Z][\w.]*)['"]/g)) {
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
