// Every literal translation key a screen asks for must exist in the
// dictionaries, both languages must carry the same keys, and no file may
// declare a key twice. t() falls back to the key itself, so a deleted or
// misspelled key ships as raw text like "admin.analytics.egp" on the page.
// That is how a money formatter survived deleting its own key.
//
// The keys come from the dictionary objects themselves, not from their source
// text. A text scan read keys only where they were indented by two spaces and
// quoted a certain way, so the 63 keys in ar-promos.ts, written with double
// quotes, were invisible to it: the check printed "1554 keys in both languages"
// while the truth was 1617, and it never once compared the promo dictionary.
//
// The set here is the set the app has: src/i18n/index.tsx spreads these modules
// into each language, so the merge is read from that file rather than assumed.
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';

const dictionaryFiles = readdirSync('src/i18n')
  .filter((file) => /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file))
  .sort();

const entry = readFileSync('src/i18n/index.tsx', 'utf8');

/** file per exported name, from index.tsx's own imports */
const fileOf = new Map(
  [...entry.matchAll(/import \{ (\w+) \} from '\.\/([\w.-]+)'/g)].map((match) => [
    match[1] as string,
    (match[2] as string).endsWith('.ts') ? (match[2] as string) : `${match[2]}.ts`,
  ]),
);

/** The modules index.tsx spreads into one language, in order: the app's dictionary. */
function spreadNames(lang: 'ar' | 'en'): string[] {
  const block = entry.split(`  ${lang}: {`)[1]?.split('  },')[0] ?? '';
  return [...block.matchAll(/\.\.\.(\w+)/g)].map((match) => match[1] as string);
}

async function exported(file: string): Promise<Record<string, unknown>> {
  return (await import(new URL(`../src/i18n/${file}`, import.meta.url).href)) as Record<string, unknown>;
}

async function dictionaryKeys(lang: 'ar' | 'en'): Promise<Set<string>> {
  const names = spreadNames(lang);
  // a parse that silently found nothing would pass every test below
  assert.ok(names.length >= 20, `expected index.tsx to spread the ${lang} modules, found ${names.length}`);
  const keys = new Set<string>();
  for (const name of names) {
    const file = fileOf.get(name);
    assert.ok(file, `index.tsx spreads ${name} but imports no file for it`);
    const module = await exported(file);
    const object = module[name] as Record<string, string> | undefined;
    assert.ok(object, `${file} does not export ${name}`);
    for (const key of Object.keys(object)) keys.add(key);
  }
  return keys;
}

const arKeys = await dictionaryKeys('ar');
const enKeys = await dictionaryKeys('en');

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

test('every dictionary file reaches the app dictionary', async () => {
  const reachable: Record<'ar' | 'en', Set<string>> = { ar: arKeys, en: enKeys };
  const orphans: string[] = [];
  for (const file of dictionaryFiles) {
    const lang = file.startsWith('ar') ? 'ar' : 'en';
    const module = await exported(file);
    const contributes = Object.values(module).some(
      (value) =>
        value !== null &&
        typeof value === 'object' &&
        Object.keys(value as Record<string, string>).some((key) => reachable[lang].has(key)),
    );
    if (!contributes) orphans.push(`src/i18n/${file}`);
  }
  // a file that stopped being spread, or was never spread, is a whole screen
  // falling back to raw keys: 1617 -> 1554 in both languages at once would
  // otherwise still pass every other test here
  assert.deepEqual(orphans, [], 'dictionary files whose keys never reach the app');
});

test('no key is declared twice', () => {
  const declared = (lang: 'ar' | 'en') =>
    dictionaryFiles
      .filter((file) => file.startsWith(lang))
      .flatMap((file) =>
        [...readFileSync(`src/i18n/${file}`, 'utf8').matchAll(/^\s*["']([^"']+)["']\s*:/gm)].map(
          (match) => `${file}: ${match[1]}`,
        ),
      );
  for (const lang of ['ar', 'en'] as const) {
    const seen = new Map<string, string[]>();
    for (const entryOfFile of declared(lang)) {
      const key = entryOfFile.slice(entryOfFile.indexOf(': ') + 2);
      seen.set(key, [...(seen.get(key) ?? []), entryOfFile.slice(0, entryOfFile.indexOf(':'))]);
    }
    const duplicated = [...seen.entries()]
      .filter(([, files]) => files.length > 1)
      .map(([key, files]) => `${key} (${files.join(', ')})`)
      .sort();
    assert.deepEqual(duplicated, [], `keys declared more than once in ${lang}`);
  }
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
  const defined = new Set([...arKeys, ...enKeys]);
  const missing = [...used.entries()]
    .filter(([key]) => !defined.has(key))
    .map(([key, files]) => `${key} (${[...files].join(', ')})`);
  assert.deepEqual(missing, []);
});
