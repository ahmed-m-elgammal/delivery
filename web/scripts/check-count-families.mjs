// Fails when an Arabic string puts a count in front of a noun without a family.
//
// This is the dictionary half of the count gate. check-count-strings.mjs asks
// what a call site hands a key; this asks whether the key has a family to hand
// it to. A key that prints {count} in front of a noun is right at exactly one
// number unless a plural family stands behind it, and a call-site check cannot
// see that, because a fixed sentence with a bare numeral under an unlisted name
// passes it.
//
// So every candidate here names a decision: it is a family member (one of the
// branches one/two/few/many/zero/other, dotted or camelCase), or it is in
// count-family-exceptions.mjs with a reason, a file:line and the expression at
// that line. The exception's proof is re-read on every run, so an entry cannot
// rot quietly: a moved call site or a call that started passing a bare number
// fails the run and prints where it is now.
//
// Which way it fails: a key whose placeholder is not on the count-name list is
// not a candidate, so a count under an unrecognised name is missed - the same
// weakest link as the call-site check, and the same fix: add the name.
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { EXCEPTIONS } from './count-family-exceptions.mjs';

const ROOT = process.argv[2] ?? join(import.meta.dirname, '..');
const I18N = join(ROOT, 'src', 'i18n');

/** Placeholder names that hold a count of something, not money, a name or a code. */
const COUNT_PLACEHOLDERS = new Set([
  'count', 'total', 'shown', 'all', 'delivered', 'sent', 'rejected', 'days', 'uses',
  'orders', 'parts', 'items', 'waiting', 'refusals', 'customers', 'vendors', 'riders', 'n',
  'countOrders', 'deliveries', 'newOnes', 'flagged',
]);

/** A placeholder that already carries its noun, built upstream by a family call. */
const ROUTED_NAME = /(Noun|Clause)$/;

const CATEGORIES = ['zero', 'one', 'two', 'few', 'many', 'other'];

const files = readdirSync(I18N).filter((file) => /^ar(-[a-z0-9-]+)?\.ts$/.test(file));
if (files.length === 0) {
  console.error(`count families failed\nno Arabic dictionary under ${I18N}`);
  process.exit(1);
}

const entries = new Map();
for (const file of files) {
  const source = readFileSync(join(I18N, file), 'utf8');
  for (const match of source.matchAll(/^ {2}['"]([A-Za-z0-9.\-]+)['"]:\s*(['"])((?:\\[\s\S]|(?!\2)[^\\])*)\2/gms)) {
    entries.set(match[1], { value: match[3], file });
  }
}

/** Branches of a family, dotted and camelCase, matched exactly on the tail. */
const familyMembers = new Set();
for (const key of entries.keys()) {
  const dot = key.lastIndexOf('.');
  const tail = dot === -1 ? key : key.slice(dot + 1);
  if (CATEGORIES.includes(tail)) {
    familyMembers.add(key);
    continue;
  }
  const camel = CATEGORIES.map((c) => c[0].toUpperCase() + c.slice(1)).find((c) => key.endsWith(c));
  if (camel !== undefined && key.length > camel.length) familyMembers.add(key);
}

const candidates = [];
for (const [key, { value, file }] of entries) {
  if (familyMembers.has(key)) continue;
  const placeholders = [...value.matchAll(/\{(\w+)\}/g)].map((match) => match[1]);
  const bare = placeholders.filter((name) => COUNT_PLACEHOLDERS.has(name) && !ROUTED_NAME.test(name));
  if (bare.length === 0) continue;
  candidates.push({ key, file, bare, value });
}

const findings = [];
for (const candidate of candidates) {
  if (EXCEPTIONS.has(candidate.key)) continue;
  const shown = candidate.bare.map((name) => `{${name}}`).join(', ');
  findings.push(`  ${candidate.file}  ${candidate.key}  ${shown}  ${candidate.value.slice(0, 70)}`);
}

// An exception whose key no longer needs one is a decision nothing is holding:
// it is deleted, not left standing for the next reader to trust.
const stale = [...EXCEPTIONS.keys()].filter((key) => !candidates.some((candidate) => candidate.key === key));

// The proof has to still be where the entry says it is.
const broken = [];
for (const [key, entry] of EXCEPTIONS) {
  const [path, line] = String(entry.site ?? '').split(':');
  if (!path || !line || !entry.proof) {
    broken.push(`  ${key}  the entry needs a site as file:line and the expression at that line`);
    continue;
  }
  let text;
  try {
    text = readFileSync(join(ROOT, path), 'utf8').split('\n');
  } catch {
    broken.push(`  ${key}  ${entry.site} does not open`);
    continue;
  }
  const at = Number(line);
  const near = text.slice(Math.max(0, at - 4), at + 3).join('\n');
  if (!near.includes(entry.proof)) {
    const found = text.findIndex((row) => row.includes(entry.proof));
    broken.push(
      `  ${key}  ${entry.site} no longer holds ${JSON.stringify(entry.proof)}` +
        (found === -1 ? ' and the file no longer contains it at all' : `; it is at ${path}:${found + 1}`),
    );
  }
}

if (findings.length > 0) {
  console.error(
    `count families failed\n${findings.length} Arabic string(s) put a count in front of a noun with no family behind them:\n${findings.join('\n')}\n\n` +
      'Give the key a family (one/two/few/many) and pass the phrase in, or add it to scripts/count-family-exceptions.mjs with a reason, a site as file:line and the expression at that line.',
  );
}
if (stale.length > 0) {
  console.error(`count families failed\n${stale.length} exception(s) name a key that no longer needs one: ${stale.join(', ')}\n\nDelete the entry, or say what it is still holding.`);
}
if (broken.length > 0) {
  console.error(`count families failed\n${broken.length} exception(s) no longer prove what they claim:\n${broken.join('\n')}\n\nUpdate the entry to the call site as it is now.`);
}
if (findings.length > 0 || stale.length > 0 || broken.length > 0) process.exit(1);

console.log(`count families OK: ${candidates.length} count-bearing key(s), ${EXCEPTIONS.size} exception(s) with a proof, ${entries.size} Arabic key(s) read`);
