// Fails when code references a translation key that is in neither dictionary.
//
// check-i18n.mjs proves the two dictionaries agree with each other. It cannot
// see a call site, so a key that is referenced in code and missing from both
// dictionaries passes every gate and prints itself on the screen. That is how
// topbar.pausedNotice survived a rename on #342.
//
// A key can reach t() from further away than its argument list:
//
//   t('promo.statusDraft')                 the literal is in the call
//   t(n === 1 ? 'a.one' : 'a.other')       a literal in a ternary or plural set
//   t(STATUS_KEY[status])                  a map whose values are the keys
//   t(item.labelKey)                       a field on a record
//   t(`admin.audit.action.${code}`)        a namespace with a hole in it
//
// Only the last two cannot be read as written. So the rule here is blunt on
// purpose: every key-shaped string literal under src/, outside src/i18n/, is a
// reference, wherever it sits. A field named `labelKey` is not required, and
// neither is a t( call. If a key-shaped string ever appears that is not a
// translation key, the fix is a visible exception in this file, never a silent
// narrowing of the rule.
//
// What is left over is counted and printed on every run, green included, so the
// green line cannot be read as "every key on screen is fine".
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';

const SOURCE_ROOT = 'src';
const DICTIONARY_DIR = join(SOURCE_ROOT, 'i18n');

const dictionaryFiles = readdirSync(DICTIONARY_DIR).filter((file) => /^(ar|en)(-[a-z0-9-]+)?\.ts$/.test(file));
const keysOf = (lang) =>
  new Set(
    dictionaryFiles
      .filter((file) => file.startsWith(lang))
      .flatMap((file) =>
        // a dictionary may be written with either quote, and a file written with
        // double quotes is invisible to a single-quote pattern
        [...readFileSync(join(DICTIONARY_DIR, file), 'utf8').matchAll(/^ {2}['"]([^'"]+)['"]:/gm)].map((m) => m[1]),
      ),
  );

const arKeys = keysOf('ar');
const enKeys = keysOf('en');
if (arKeys.size === 0 || enKeys.size === 0) {
  console.error('i18n key check failed\nno ar or en dictionary found under src/i18n');
  process.exit(1);
}

const sourceFiles = [];
(function walk(dir) {
  for (const entry of readdirSync(dir)) {
    const path = join(dir, entry);
    if (statSync(path).isDirectory()) {
      if (path !== DICTIONARY_DIR) walk(path);
    } else if (/\.(ts|tsx)$/.test(entry)) {
      sourceFiles.push(path);
    }
  }
})(SOURCE_ROOT);

/** A key looks like `feature.thing`: a dot, no spaces, no leading uppercase. */
const keyShaped = (text) => /^[a-z][A-Za-z0-9-]*(\.[A-Za-z0-9-]+)+$/.test(text);

/**
 * A file name is not a translation key, even when it has a dot in it:
 * `marketak-menu-template.csv` is the name of a downloaded file.
 */
const fileNameShaped = (text) => /\.(csv|tsv|json|txt|png|jpe?g|webp|svg|pdf|xlsx?|zip|heic)$/.test(text);

/** The categories a plural base can be written under: `photo.sentTitle.one`, `.few`, ... */
const PLURAL_CATEGORIES = ['zero', 'one', 'two', 'few', 'many', 'other'];

/**
 * `plural('photo.sentTitle', count)` is handed the base, and the dictionary
 * carries the base's forms: photo.sentTitle.one, .two, .few, .many. A base is
 * present when any of its forms is; a renamed base has none of them and fails.
 */
const hasPluralForms = (keys, base) => PLURAL_CATEGORIES.some((category) => keys.has(`${base}.${category}`));

/** A namespace with a hole after it: the static head of `admin.audit.action.${code}`. */
const namespaceShaped = (text) => /^[a-z][A-Za-z0-9-]*(\.[A-Za-z0-9-]+)*\.$/.test(text);

/**
 * Every string written in a file, with its offset and whether it was a template.
 *
 * This has to be a small lexer rather than a regex. A regex that pairs quotes
 * lets the empty pair in `a === ''` swallow the quotes around the next literal,
 * so the keys after it stop looking like strings; an apostrophe in a comment
 * ("the call's key") does the same to a walker that does not skip comments; and
 * a quote inside a regex literal opens a string that never closes. All three
 * were real on this tree.
 */
const REGEX_MAY_FOLLOW = new Set(['', '(', ',', '=', ':', '[', '!', '&', '|', '?', '{', '}', ';', '+', '-', '*', '%', '~', '^', '<', '>']);

function readQuoted(text, start, quote) {
  let index = start + 1;
  for (; index < text.length; index += 1) {
    if (text[index] === '\\') index += 1;
    else if (text[index] === quote) return { value: text.slice(start + 1, index), end: index + 1 };
  }
  return { value: text.slice(start + 1), end: text.length };
}

function readTemplate(text, start) {
  let index = start + 1;
  let depth = 0;
  for (; index < text.length; index += 1) {
    const char = text[index];
    if (char === '\\') index += 1;
    else if (depth === 0 && char === '`') return { value: text.slice(start + 1, index), end: index + 1 };
    else if (char === '$' && text[index + 1] === '{') {
      depth += 1;
      index += 1;
    } else if (depth > 0 && char === '}') depth -= 1;
    else if (depth > 0 && (char === "'" || char === '"')) index = readQuoted(text, index, char).end - 1;
  }
  return { value: text.slice(start + 1), end: text.length };
}

function readRegex(text, start) {
  let index = start + 1;
  let inClass = false;
  for (; index < text.length; index += 1) {
    const char = text[index];
    if (char === '\\') index += 1;
    else if (char === '[') inClass = true;
    else if (char === ']') inClass = false;
    else if (char === '/' && !inClass) return index + 1;
    else if (char === '\n') return start + 1;
  }
  return index;
}

function stringLiterals(text) {
  const found = [];
  let previous = '';
  for (let index = 0; index < text.length; ) {
    const char = text[index];
    if (char === '/' && text[index + 1] === '/') {
      const newline = text.indexOf('\n', index);
      index = newline === -1 ? text.length : newline + 1;
      continue;
    }
    if (char === '/' && text[index + 1] === '*') {
      const end = text.indexOf('*/', index + 2);
      index = end === -1 ? text.length : end + 2;
      continue;
    }
    if (char === '/' && REGEX_MAY_FOLLOW.has(previous)) {
      index = readRegex(text, index);
      previous = 'x';
      continue;
    }
    if (char === "'" || char === '"') {
      const quoted = readQuoted(text, index, char);
      found.push({ value: quoted.value, template: false, index });
      index = quoted.end;
      previous = 'x';
      continue;
    }
    if (char === '`') {
      const template = readTemplate(text, index);
      found.push({ value: template.value, template: true, index });
      index = template.end;
      previous = 'x';
      continue;
    }
    if (!/\s/.test(char)) previous = char;
    index += 1;
  }
  return found;
}

/** The text between the parentheses of the call that starts at `open`. */
function callArguments(source, open) {
  let depth = 0;
  let index = open;
  let quote = null;
  for (; index < source.length; index += 1) {
    const char = source[index];
    if (quote) {
      if (char === '\\') index += 1;
      else if (char === quote) quote = null;
      continue;
    }
    if (char === "'" || char === '"' || char === '`') quote = char;
    else if (char === '(') depth += 1;
    else if (char === ')') {
      depth -= 1;
      if (depth === 0) return source.slice(open + 1, index);
    }
  }
  return source.slice(open + 1);
}

/** The static head of a template literal, when the hole comes after a namespace. */
function namespacePrefix(args) {
  const open = args.indexOf('`');
  if (open === -1) return null;
  const hole = args.indexOf('${', open);
  const close = args.indexOf('`', open + 1);
  if (hole === -1 || (close !== -1 && close < hole)) return null;
  const head = args.slice(open + 1, hole);
  return namespaceShaped(head) ? head : null;
}

/**
 * Key-shaped strings that are not translation keys.
 *
 * The demo build has no backend, so a read that fails has to be asked for:
 * `?demoFail=1` makes every read after the first throw, and the switch is named
 * with a dotted string per screen so one screen's demo cannot fail another's
 * read. A name like `settlements.accounts` is shaped exactly like a key and this
 * file cannot tell the two apart, so each selector is listed here with the read
 * it fails.
 *
 * Adding one: the string must be a switch, never copy. If it ever needs a
 * dictionary entry it is a key, and it belongs in src/i18n instead.
 */
const DEMO_FAIL_SELECTORS = new Map([
  ['ops.timing', 'the operations overview timing read'],
  ['settlements.accounts', 'the settlements account list read'],
]);

/**
 * Key-shaped strings that are not translation keys at all, listed one by one and
 * with the reason, so the rule above stays blunt: everything else key-shaped in
 * src/ is a reference and must exist in both dictionaries.
 */
const NOT_TRANSLATION_KEYS = new Map([
  // a localStorage key, read and written in src/features/session/data/acting-store.ts
  ['marketak.actingStore', 'the store the dashboard is acting for'],
  // a localStorage key, read and written in
  // src/features/menu-board/domain/draftColumns.ts: the columns a shop added
  // that no catalog stands behind yet
  ['marketak.menuDraftColumns', 'the menu columns this browser keeps'],
  // the reserved domain every shop login lives on, in
  // src/features/admin-vendors/domain/vendor-login.ts: an address, not copy
  ['marketak.internal', 'the reserved domain shop logins are made on'],
]);

const referenced = new Map(); // key -> first place it is written
const namespaces = new Map(); // namespace prefix -> first place it is written
const dynamic = new Map(); // file -> how many calls could not be resolved

for (const file of sourceFiles) {
  const source = readFileSync(file, 'utf8');
  const lineOf = (index) => source.slice(0, index).split('\n').length;

  for (const literal of stringLiterals(source)) {
    if (literal.template) {
      // `admin.audit.action.${code}` cannot be resolved, but its namespace can:
      // if the dictionary has nothing under that prefix the call renders the key
      const head = literal.value.split('${')[0];
      if (namespaceShaped(head) && !namespaces.has(head)) {
        namespaces.set(head, `${file}:${lineOf(literal.index)}`);
      }
      continue;
    }
    if (!keyShaped(literal.value) || fileNameShaped(literal.value)) continue;
    if (DEMO_FAIL_SELECTORS.has(literal.value)) continue;
    if (NOT_TRANSLATION_KEYS.has(literal.value)) continue;
    if (!referenced.has(literal.value)) referenced.set(literal.value, `${file}:${lineOf(literal.index)}`);
  }

  // the count of calls whose key cannot be read from the call itself
  for (const match of source.matchAll(/\bt\(\s*(?=\S)/g)) {
    const args = callArguments(source, source.indexOf('(', match.index));
    const literalKeys = stringLiterals(args).filter((literal) => !literal.template && keyShaped(literal.value));
    if (literalKeys.length === 0 && !namespacePrefix(args)) {
      dynamic.set(file, (dynamic.get(file) ?? 0) + 1);
    }
  }
}

const hasUnder = (keys, prefix) => [...keys].some((key) => key.startsWith(prefix));
const inLanguage = (keys, key) => keys.has(key) || hasPluralForms(keys, key);
const missing = [...referenced].filter(([key]) => !inLanguage(arKeys, key) || !inLanguage(enKeys, key));
const missingNamespaces = [...namespaces].filter(([prefix]) => !hasUnder(arKeys, prefix) || !hasUnder(enKeys, prefix));
const unresolved = [...dynamic.values()].reduce((total, count) => total + count, 0);

if (missing.length || missingNamespaces.length) {
  const lines = missing.map(([key, where]) => {
    const absent = [!inLanguage(arKeys, key) ? 'ar' : null, !inLanguage(enKeys, key) ? 'en' : null].filter(Boolean).join(' and ');
    return `  ${where}  ${key}  (missing in ${absent})`;
  });
  for (const [prefix, where] of missingNamespaces) {
    const absent = [!hasUnder(arKeys, prefix) ? 'ar' : null, !hasUnder(enKeys, prefix) ? 'en' : null].filter(Boolean).join(' and ');
    lines.push(`  ${where}  ${prefix}*  (nothing under this prefix in ${absent})`);
  }
  const total = missing.length + missingNamespaces.length;
  console.error(`i18n key check failed\n${total} key(s) referenced in code but not in the dictionaries:\n${lines.join('\n')}`);
  if (unresolved) console.error(`\n${unresolved} call(s) take their key from a variable, so the key itself was not read there.`);
  process.exit(1);
}

console.log(
  `i18n keys OK: ${referenced.size} keys referenced in code, all present in both languages` +
    (namespaces.size ? `, and ${namespaces.size} namespace(s) built with a hole in the middle are present in both` : '') +
    (DEMO_FAIL_SELECTORS.size ? `, and ${DEMO_FAIL_SELECTORS.size} demo-fail selector(s) excluded by name` : ''),
);
if (unresolved) {
  console.log(`${unresolved} call(s) take their key from a variable - so this covers every key written in src/, not every key on screen`);
}
