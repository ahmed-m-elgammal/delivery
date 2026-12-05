// Fails when an Arabic string interpolates a bare count in front of a noun.
//
// Arabic agrees the noun with the number: one, two, three-to-ten, and eleven
// and up each take a different shape, and a fixed sentence is right at only one
// of them. That is how «1 مستنيين» reached a screen.
//
// The rule is checked at the call site, not in the dictionary, because the same
// string can be fed an agreed phrase by one caller and a bare numeral by
// another. A placeholder is routed when the call that supplies it builds the
// phrase with countNoun/formatPlural (directly, through a local name bound to
// one, or through a PlainFormat `f.countNoun`); it holds money rather than a
// count when the call formats an amount; and it is a defect when the call drops
// a bare numeral (formatCount, countText, `f.count`, a raw number) in front of
// the noun the dictionary prints after it. Which way it fails: a bare value
// under an unlisted name passes (most are money, ids); a numeral formatter is
// caught whatever the name, so only a count arriving as a plain function
// parameter can slip through unseen.
//
// A key is found through every shape this tree uses to reach t(): a literal, a
// ternary of literals, and a template whose hole stands for a namespace segment
// (`admin.money.settle.${type}.lead`). The arguments are read as the object
// literal that follows the key, which is where both shapes put them:
// `t('key', { vars })` and `return { key: 'key', vars: { ... } }`.
//
// The exception list is the point of the file: a count that needs no family -
// no noun after it, a page position in an X of Y pair, a clock abbreviation, a
// list of names - is named here with the reason, so the next person reads a
// decision rather than a rule quietly bending. An exception that no longer
// matches a count is printed too, so the list cannot rot.
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = process.argv[2] ?? '.';
const I18N = join(ROOT, 'src', 'i18n');
const SOURCE_ROOT = join(ROOT, 'src');

/** Placeholder names that hold a count of something, not money, a name or a code. */
const COUNT_PLACEHOLDERS = new Set([
  'count', 'total', 'shown', 'all', 'delivered', 'sent', 'rejected', 'days', 'uses',
  'orders', 'parts', 'items', 'waiting', 'refusals', 'customers', 'vendors', 'riders', 'n',
  'countOrders', 'deliveries', 'newOnes', 'flagged',
]);

/** A placeholder that already carries its noun, built upstream by a family call. */
const ROUTED_NAME = /(Noun|Clause)$/;

/** The plural categories a family is written under, dotted and camelCase. */
const CATEGORIES = ['zero', 'one', 'two', 'few', 'many', 'other'];

const FAMILY_CALL = /\b(?:countNoun|formatPlural|stepClause)\s*\(/;
const MONEY_CALL = /\b(?:f\.)?money\s*\(|\bformatMoney\s*\(|\bformatPrice\s*\(|\bprice\s*\(/;
const NUMERAL_CALL = /\b(?:formatCount|countText|formatNumber|numberText)\s*\(|\bcount\s*\(/;

/**
 * Counts that need no family, with the reason. "No noun follows" is a reason;
 * "not a count" is not - say what the number is.
 */
const EXCEPTIONS = new Map([
  ['admin.audit.count', '«{shown} من {total}»: two bare numbers, no noun to agree.'],
  ['admin.customers.range', '«{from} إلى {to} من {total}»: a page range, three bare numbers.'],
  ['admin.orders.moreItems', '«+{count} كمان»: the count has no noun after it.'],
  ['admin.orders.assign.carrying', '«شايل {count}»: the rider row says what is carried, so no noun follows the count.'],
  ['admin.stuck.count', '«متعطل دلوقتي: {count}»: a figure on its own; the card title carries the noun.'],
  ['insights.soldCount', '«اتباع {count}»: the item line carries the noun, so none follows the count.'],
  ['admin.money.settle.ofAll', '«من {all}»: a position in an of-all pair; the tile label carries the noun.'],
  ['admin.plain.customers.lead', '«{shown} من {totalCustomers}»: a page position; the noun follows the total, which is routed.'],
  ['admin.plain.customers.leadNone', '«{shown} من {totalCustomers}»: the same page position.'],
  ['admin.analytics.cash.atRiskHint', '«{hours} س»: a duration with its unit; «س» does not inflect for count.'],
  ['admin.analytics.cash.age', '«{hours} س»: the same unit, does not inflect.'],
  ['admin.orders.elapsedMinutes', '«{minutes} د»: a duration with its unit; «د» does not inflect.'],
  ['admin.orders.elapsedHours', '«{hours} س و{minutes} د»: two durations with their units.'],
  ['admin.plain.board.longest', '«{minutes} د»: a duration with its unit.'],
  ['admin.plain.orders.oldest', '«{minutes} د»: a duration with its unit.'],
  ['order.acceptedAt', '«{minutes} د»: a duration with its unit.'],
  ['order.riderAssigned', '«{minutes} د»: a duration with its unit.'],
  ['admin.orders.itemLine', '«{qty}× {name}»: a quantity against its item name, the multiplication sign carries it.'],
  ['admin.orders.refusal.count', '«{used} من {max}»: two bare numbers, no noun to agree.'],
  ['admin.settings.error.range', '«من {min} إلى {max}»: two bare numbers.'],
  ['menu.showing', '«من {first} لـ {last}»: a page range, no noun after either number; the noun follows the total, which is routed.'],
  ['hours.splitWarning', '«{days}»: a list of day names, not a count.'],
  ['admin.money.settle.vendor.lead', '«{total}» is the amount owed, a preformatted string in settleLead; «{all}» and «{owing}» are routed there with countNoun.'],
  ['admin.money.settle.rider.lead', '«{total}» is the cash held, a preformatted string; «{all}» and «{holding}» are routed in settleLead.'],
]);

const dictionaryFiles = readdirSync(I18N).filter((file) => /^ar(-[a-z0-9-]+)?\.ts$/.test(file));
if (dictionaryFiles.length === 0) {
  console.error(`count check failed\nno Arabic dictionary under ${I18N}`);
  process.exit(1);
}

const entries = new Map();
for (const file of dictionaryFiles) {
  const source = readFileSync(join(I18N, file), 'utf8');
  // a key segment can be camelCase: `admin.opsplain.timing.leadNoLate` is a key,
  // and a pattern that only took lower case skipped it without a word
  for (const match of source.matchAll(/^ {2}['"]([A-Za-z0-9.\-]+)['"]:\s*(['"])((?:\\[\s\S]|(?!\2)[^\\])*)\2/gms)) {
    entries.set(match[1], { value: match[3], file });
  }
}

/**
 * Family branches, dotted (`x.few`) and camelCase (`summaryFew`), so a branch is
 * not read as a lone string. The match is exact on purpose: `leadNone` is not a
 * branch of anything, and a suffix test would have swallowed it.
 */
const familyMembers = new Set();
for (const key of entries.keys()) {
  const dot = key.lastIndexOf('.');
  const tail = dot === -1 ? key : key.slice(dot + 1);
  if (CATEGORIES.includes(tail)) {
    familyMembers.add(key);
    continue;
  }
  const camel = CATEGORIES.map((category) => category[0].toUpperCase() + category.slice(1)).find((category) =>
    key.endsWith(category),
  );
  if (camel !== undefined && key.length > camel.length) familyMembers.add(key);
}

function readQuoted(text, start, quote) {
  for (let index = start + 1; index < text.length; index += 1) {
    if (text[index] === '\\') index += 1;
    else if (text[index] === quote) return { value: text.slice(start + 1, index), end: index + 1 };
  }
  return { value: text.slice(start + 1), end: text.length };
}

function readTemplate(text, start) {
  let depth = 0;
  for (let index = start + 1; index < text.length; index += 1) {
    const char = text[index];
    if (char === '\\') index += 1;
    else if (depth === 0 && char === '`') return { value: text.slice(start + 1, index), end: index + 1 };
    else if (char === '$' && text[index + 1] === '{') {
      depth += 1;
      index += 1;
    } else if (depth > 0 && char === '}') depth -= 1;
  }
  return { value: text.slice(start + 1), end: text.length };
}

/** `const name = <expression>` in a file, so a local formatter is not a stranger. */
function bindingsOf(source) {
  const found = new Map();
  for (const match of source.matchAll(/(?:const|let)\s+([A-Za-z_$][\w$]*)\s*(?::[^=\n]+)?=\s*/g)) {
    const start = match.index + match[0].length;
    let depth = 0;
    let end = start;
    for (; end < source.length && end - start < 600; end += 1) {
      const char = source[end];
      if (char === '(' || char === '[' || char === '{') depth += 1;
      else if (char === ')' || char === ']' || char === '}') {
        if (depth === 0) break;
        depth -= 1;
      } else if (char === ';' && depth === 0) break;
      else if (char === '\n' && depth === 0 && !/^\s*\./.test(source.slice(end, end + 40))) break;
    }
    found.set(match[1], source.slice(start, end));
  }
  return found;
}

/** A share the sentence prints with a percent sign is not a count in front of a noun. */
function isRate(value, name) {
  return new RegExp(`\\{${name}\\}\\s*%`).test(value);
}

/** The object literal that follows a key, which holds the call's arguments. */
function objectAfter(source, from) {
  const open = source.indexOf('{', from);
  if (open === -1) return null;
  let depth = 0;
  for (let index = open; index < source.length; index += 1) {
    const char = source[index];
    if (char === "'" || char === '"') {
      index = readQuoted(source, index, char).end - 1;
      continue;
    }
    if (char === '`') {
      index = readTemplate(source, index).end - 1;
      continue;
    }
    if (char === '{') depth += 1;
    else if (char === '}') {
      depth -= 1;
      if (depth === 0) return source.slice(open + 1, index);
    }
  }
  return null;
}

/** The top-level `name: value` entries of an object, and bare `name` shorthand. */
function entriesOf(object) {
  const found = new Map();
  const pieces = [];
  let depth = 0;
  let start = 0;
  for (let index = 0; index < object.length; index += 1) {
    const char = object[index];
    if (char === "'" || char === '"') {
      index = readQuoted(object, index, char).end - 1;
      continue;
    }
    if (char === '`') {
      index = readTemplate(object, index).end - 1;
      continue;
    }
    if (char === '(' || char === '[' || char === '{') depth += 1;
    else if (char === ')' || char === ']' || char === '}') depth -= 1;
    else if (char === ',' && depth === 0) {
      pieces.push(object.slice(start, index));
      start = index + 1;
    }
  }
  pieces.push(object.slice(start));
  for (const piece of pieces) {
    const text = piece.trim();
    if (text === '') continue;
    const named = text.match(/^([A-Za-z_$][\w$]*)\s*:\s*([\s\S]+)$/);
    if (named) found.set(named[1], named[2].trim());
    else if (/^[A-Za-z_$][\w$]*$/.test(text)) found.set(text, text);
  }
  return found;
}

/** What a supplied expression is: an agreed phrase, money, or a bare number. */
function kindOf(expression, bindings, depth = 0) {
  if (FAMILY_CALL.test(expression)) return 'family';
  if (MONEY_CALL.test(expression)) return 'money';
  if (NUMERAL_CALL.test(expression)) return 'numeral';
  const identifier = expression.match(/^[A-Za-z_$][\w$]*(?:\.[\w$]+)*$/);
  if (identifier && depth < 3) {
    const bound = bindings.get(identifier[0].split('.')[0]);
    if (bound !== undefined) return kindOf(bound, bindings, depth + 1);
  }
  return 'bare';
}

const sourceFiles = [];
(function walk(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) {
      if (path !== I18N) walk(path);
    } else if (/\.(ts|tsx)$/.test(entry.name)) sourceFiles.push(path);
  }
})(SOURCE_ROOT);

/** key -> placeholder -> how its call supplies it, over every call site in the tree. */
const verdicts = new Map();
const loud = (kind) => ['bare', 'numeral'].includes(kind);
const record = (key, name, verdict) => {
  if (!verdicts.has(key)) verdicts.set(key, new Map());
  const seen = verdicts.get(key).get(name);
  // the loudest verdict wins: one caller dropping a bare number is the defect
  if (seen === undefined || (loud(verdict.kind) && !loud(seen.kind))) verdicts.get(key).set(name, verdict);
};

/** Where a key is written in a file: a quoted literal, or a template with a hole in it. */
function sitesOf(source, key) {
  const sites = [];
  for (const quote of ["'", '"']) {
    for (let from = 0; ; ) {
      const at = source.indexOf(quote + key + quote, from);
      if (at === -1) break;
      sites.push(at);
      from = at + 1;
    }
  }
  const segments = key.split('.');
  for (let cut = 1; cut < segments.length; cut += 1) {
    const head = segments.slice(0, cut).join('.');
    const tail = `.${segments.slice(cut).join('.')}`;
    const at = source.indexOf(`${head}.${'${'}`);
    if (at === -1) continue;
    const close = source.indexOf('}', at);
    // the static text after the hole has to be the rest of the key
    if (close !== -1 && source.slice(close + 1, close + 1 + tail.length) === tail) sites.push(at);
  }
  return sites;
}

for (const file of sourceFiles) {
  const source = readFileSync(file, 'utf8');
  const bindings = bindingsOf(source);
  const short = file.split('/').slice(-1)[0];
  for (const [key, { value }] of entries) {
    const placeholders = [...value.matchAll(/\{(\w+)\}/g)].map((match) => match[1]);
    const bare = placeholders.filter((name) => COUNT_PLACEHOLDERS.has(name) && !ROUTED_NAME.test(name));
    // a key is read whenever it interpolates anything: the name of a count is
    // not evidence, only the value the call supplies is
    if (placeholders.length === 0) continue;
    if (familyMembers.has(key)) continue;
    for (const site of sitesOf(source, key)) {
      const object = objectAfter(source, site);
      if (object === null) continue;
      const supplied = entriesOf(object);
      for (const [name, expression] of supplied) {
        const kind = kindOf(expression, bindings);
        // a numeral under any name is the defect: a count called `howMany` is
        // still a count in front of a noun. A bare value is only read as a count
        // when the name says so, because most bare values are money or a code.
        if (kind === 'numeral' && !isRate(value, name)) {
          record(key, name, { kind, file: short, expression });
          continue;
        }
        if (!bare.includes(name) || expression === undefined) continue;
        record(key, name, { kind, file: short, expression });
      }
    }
  }
}

// a candidate with no call site at all is a defect the guard cannot read, so it
// says so rather than passing it in silence
for (const [key, { value }] of entries) {
  const placeholders = [...value.matchAll(/\{(\w+)\}/g)].map((match) => match[1]);
  const bare = placeholders.filter((name) => COUNT_PLACEHOLDERS.has(name) && !ROUTED_NAME.test(name));
  if (bare.length === 0 || familyMembers.has(key) || verdicts.has(key)) continue;
  for (const name of bare) {
    record(key, name, { kind: 'bare', file: 'no call site', expression: 'nothing in src/ supplies this count' });
  }
}

const findings = [];
for (const [key, supplied] of verdicts) {
  if (EXCEPTIONS.has(key)) continue;
  const offending = [...supplied].filter(([, verdict]) => ['bare', 'numeral'].includes(verdict.kind));
  if (offending.length === 0) continue;
  const [name, where] = offending[0];
  const shown = offending.map(([placeholder]) => `{${placeholder}}`).join(', ');
  const expression = where.expression.replace(/\s+/g, ' ').slice(0, 60);
  findings.push(`  ${entries.get(key).file}  ${key}  ${shown}  (${where.file}: ${expression})`);
}

const stale = [...EXCEPTIONS.keys()].filter((key) => !verdicts.has(key));

if (findings.length > 0) {
  console.error(
    `count check failed\n${findings.length} Arabic string(s) put a bare count in front of a noun:\n${findings.join('\n')}\n\n` +
      'Build the count with countNoun/formatPlural and pass it as {somethingNoun}, or add the key to EXCEPTIONS with the reason it needs no family.',
  );
  if (stale.length > 0) console.error(`\n${stale.length} exception(s) name a key that no longer interpolates a count: ${stale.join(', ')}`);
  process.exit(1);
}

console.log(
  `counts OK: every Arabic count arrives with its noun, ${EXCEPTIONS.size} exception(s) named with a reason, ${verdicts.size} key(s) with a count`,
);
if (stale.length > 0) console.log(`${stale.length} exception(s) no longer match a count: ${stale.join(', ')}`);
