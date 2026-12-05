// Fails when the Arabic and English dictionaries drift apart (AGENTS.md rule 2:
// every user-visible string exists in both languages).
import { readdirSync, readFileSync } from 'node:fs';

const keysOf = (...files) =>
  files.flatMap((file) =>
    // a dictionary may be written with either quote: en-promos.ts and
    // ar-promos.ts use double quotes, and a single-quote pattern cannot see
    // them, which left 74 keys per language outside the parity check
    [...readFileSync(file, 'utf8').matchAll(/^ {2}['"]([^'"]+)['"]:/gm)].map((match) => match[1]),
  );

// a dictionary may be split into feature files to stay under the line limit,
// so the files are discovered rather than listed: a new ar-<feature>.ts or
// en-<feature>.ts is checked without anyone remembering to edit this script
const dictionaries = readdirSync('src/i18n').filter((file) => /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file));
const filesFor = (lang) =>
  dictionaries.filter((file) => file.startsWith(`${lang}`)).sort().map((file) => `src/i18n/${file}`);
const arFiles = filesFor('ar');
const enFiles = filesFor('en');
if (arFiles.length === 0 || enFiles.length === 0) {
  console.error('i18n check failed\nno ar or en dictionary found under src/i18n');
  process.exit(1);
}
const ar = keysOf(...arFiles);
const en = keysOf(...enFiles);
const missingInEn = ar.filter((key) => !en.includes(key));
const missingInAr = en.filter((key) => !ar.includes(key));
const duplicated = (keys) => keys.filter((key, index) => keys.indexOf(key) !== index);

const problems = [];
if (missingInEn.length) problems.push(`missing in en.ts: ${missingInEn.join(', ')}`);
if (missingInAr.length) problems.push(`missing in ar.ts: ${missingInAr.join(', ')}`);
if (duplicated(ar).length) problems.push(`duplicate keys in ar.ts: ${duplicated(ar).join(', ')}`);
if (duplicated(en).length) problems.push(`duplicate keys in en.ts: ${duplicated(en).join(', ')}`);

if (problems.length) {
  console.error(`i18n check failed\n${problems.join('\n')}`);
  process.exit(1);
}

console.log(`i18n OK: ${ar.length} keys in both languages`);
