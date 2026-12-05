// Fails when an Arabic string puts a count in front of a counted noun without a
// family.
//
// This is the dictionary half of the count gate. check-count-callsites.mjs asks
// what a call site hands a key; this asks whether the key has a family to hand
// it to. A key that prints {count} in front of a noun is right at exactly one
// number unless a plural family stands behind it, and a call-site check cannot
// see that, because a fixed sentence with a bare numeral under an unlisted name
// passes it.
//
// "In front of a noun" is read literally: the placeholder has to be followed by
// a word that is not a particle. «{shown} من {total}», «+{count} كمان» and a
// bare «{count}» are numerals standing alone, need no family at any number, and
// are not candidates. The first version of this file asked only whether a count
// was present, which made 41 of its 42 findings numerals with no noun after
// them; a rule that is right for the wrong reason is the failure this gate
// exists to catch, so it is not allowed to make the same one.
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
import { EXCEPTIONS, NAMES_NOT_COVERED } from './count-family-exceptions.mjs';

const ROOT = process.argv[2] ?? join(import.meta.dirname, '..');
const I18N = join(ROOT, 'src', 'i18n');

/** Placeholder names that hold a count of something, not money, a name or a code. */
const COUNT_PLACEHOLDERS = new Set([
  'count', 'shown', 'delivered', 'sent', 'rejected', 'days', 'uses',
  'orders', 'parts', 'items', 'waiting', 'refusals', 'customers', 'vendors', 'riders', 'n',
  'countOrders', 'deliveries', 'newOnes', 'flagged',
]);

/** Names that carry a sum of money rather than a count of things. A money total
 *  is not a count, so these are out of scope by name instead of by exception.
 *  The cost is exact, not hypothetical: admin.plain.riders.lead.few, .many and
 *  .other in ar-riders-plain.ts do put a count behind {total} («{total} طيارين»,
 *  «{total} طيار»), and they are read today only because they are family members
 *  and the family test runs before this one. If one of them loses its family,
 *  this check will not see it. The two settlement leads, «{total} تمن أكل» and
 *  «{total} كاش», are the money cases and are the reason for the exclusion. */
const SUMS = new Set(['total', 'all']);

/** A placeholder that already carries its noun, built upstream by a family call. */
const ROUTED_NAME = /(Noun|Clause)$/;

const CATEGORIES = ['zero', 'one', 'two', 'few', 'many', 'other'];

const files = readdirSync(I18N).filter((file) => /^ar(-[a-z0-9-]+)?\.ts$/.test(file));
if (files.length === 0) {
  console.error(`count families failed\nno Arabic dictionary under ${I18N}`);
  process.exit(1);
}

const entries = new Map();
const empty = [];
for (const file of files) {
  const source = readFileSync(join(I18N, file), 'utf8');
  // any leading whitespace, not exactly two spaces: a dictionary indented with
  // four spaces or a tab used to contribute no keys at all, and the OK line
  // still printed a total, so the file looked covered
  let read = 0;
  for (const match of source.matchAll(/^\s+['"]([A-Za-z0-9.\-]+)['"]:\s*(['"])((?:\\[\s\S]|(?!\2)[^\\])*)\2/gms)) {
    entries.set(match[1], { value: match[3], file });
    read += 1;
  }
  if (read === 0) empty.push(file);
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

/** Particles that end a number's reach: a count followed by one has no noun after it. */
const PARTICLES = new Set(['من', 'في', 'إلى', 'على', 'عن', 'كمان', 'أو', 'لحد', 'خلال', 'بس', 'لسه']);

/** The Arabic word a placeholder is followed by, or null when no word follows. */
function wordAfter(value, from) {
  const rest = value.slice(from).replace(/^\s+/, '');
  if (rest === '') return null;
  if (!/[\u0621-\u064A]/.test(rest[0])) return null;
  return rest.match(/^[\u0621-\u064A]+/)[0];
}

const candidates = [];
for (const [key, { value, file }] of entries) {
  if (familyMembers.has(key)) continue;
  const nouns = [];
  for (const match of value.matchAll(/\{(\w+)\}/g)) {
    const name = match[1];
    if (!COUNT_PLACEHOLDERS.has(name) || ROUTED_NAME.test(name)) continue;
    const word = wordAfter(value, match.index + match[0].length);
    if (word === null || PARTICLES.has(word)) continue;
    nouns.push({ name, word });
  }
  if (nouns.length === 0) continue;
  candidates.push({ key, file, bare: nouns.map((noun) => noun.name), nouns, value });
}

const findings = [];
for (const candidate of candidates) {
  if (EXCEPTIONS.has(candidate.key)) continue;
  const shown = candidate.nouns.map((noun) => `{${noun.name}} ${noun.word}`).join(', ');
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

if (empty.length > 0) {
  console.error(`count families failed\n${empty.length} Arabic dictionary file(s) yielded no keys, so nothing in them was read: ${empty.join(', ')}\n\nCheck the entry shape before trusting a green run.`);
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
if (findings.length > 0 || stale.length > 0 || broken.length > 0 || empty.length > 0) process.exit(1);

console.log(
  `count families OK: ${candidates.length} count-bearing key(s), ${EXCEPTIONS.size} exception(s) with a proof, ` +
    `${entries.size} Arabic key(s) read, ${NAMES_NOT_COVERED.length} placeholder name(s) known to be uncovered, ` +
    `${SUMS.size} name(s) out of scope as sums`,
);
