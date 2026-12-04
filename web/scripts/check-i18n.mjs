// Fails when the Arabic and English dictionaries drift apart (AGENTS.md rule 2:
// every user-visible string exists in both languages).
import { readFileSync } from 'node:fs';

const keysOf = (...files) =>
  files.flatMap((file) =>
    [...readFileSync(file, 'utf8').matchAll(/^ {2}'([^']+)':/gm)].map((match) => match[1]),
  );

// a dictionary may be split into feature files to stay under the line limit
const ar = keysOf('src/i18n/ar.ts', 'src/i18n/ar-approvals.ts');
const en = keysOf('src/i18n/en.ts', 'src/i18n/en-approvals.ts');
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
