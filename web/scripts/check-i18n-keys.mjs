// Fails when code references a translation key that is in neither dictionary.
//
// check-i18n.mjs proves the two dictionaries agree with each other. It cannot
// see a call site, so a key that is referenced in code and missing from both
// dictionaries passes every gate and prints itself on the screen. That is how
// topbar.pausedNotice survived a rename on #342.
//
// Keys are found where they are written: as a literal argument to t(), or as a
// literal inside a ternary or a plural set handed to the same call. Anything
// built at runtime - a variable, a template with a hole, a key stored on a
// record - cannot be resolved without running the app, so it is counted and
// printed rather than guessed at.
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

/**
 * Every string written inside the call, quote by quote.
 *
 * Paired with a regex this goes wrong on an empty string: `t(a === '' ? 'x.y'
 * : 'x.z')` makes the empty pair swallow the two quotes around the next
 * literal, so the keys in both branches stop looking like strings and the call
 * is counted as unresolvable. Walking the characters keeps the pairing right.
 */
function stringLiterals(text) {
  const found = [];
  let quote = null;
  let start = 0;
  for (let index = 0; index < text.length; index += 1) {
    const char = text[index];
    if (quote) {
      if (char === '\\') index += 1;
      else if (char === quote) {
        found.push(text.slice(start, index));
        quote = null;
      }
    } else if (char === "'" || char === '"' || char === '`') {
      quote = char;
      start = index + 1;
    }
  }
  return found;
}

/** A key looks like `feature.thing`: a dot, no spaces, no leading uppercase. */
const keyShaped = (text) => /^[a-z][A-Za-z0-9-]*(\.[A-Za-z0-9-]+)+$/.test(text);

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
const namespacePrefix = (args) => {
  const open = args.indexOf('`');
  if (open === -1) return null;
  const hole = args.indexOf('${', open);
  const close = args.indexOf('`', open + 1);
  if (hole === -1 || (close !== -1 && close < hole)) return null;
  const head = args.slice(open + 1, hole);
  return /^[a-z][A-Za-z0-9-]*(\.[A-Za-z0-9-]+)*\.$/.test(head) ? head : null;
};

const referenced = new Map(); // key -> first place it is written
const namespaces = new Map(); // namespace prefix -> first place it is written
const dynamic = new Map(); // file -> how many calls could not be resolved

for (const file of sourceFiles) {
  const source = readFileSync(file, 'utf8');
  for (const match of source.matchAll(/\bt\(\s*(?=\S)/g)) {
    const open = source.indexOf('(', match.index);
    const args = callArguments(source, open);
    const literals = stringLiterals(args).filter(keyShaped);
    if (literals.length === 0) {
      // `admin.audit.action.${code}` cannot be resolved, but its namespace can:
      // if the dictionary has nothing under that prefix the call renders the key
      const prefix = namespacePrefix(args);
      if (prefix) {
        const where = `${file}:${source.slice(0, match.index).split('\n').length}`;
        if (!namespaces.has(prefix)) namespaces.set(prefix, where);
      } else {
        dynamic.set(file, (dynamic.get(file) ?? 0) + 1);
      }
      continue;
    }
    for (const key of literals) {
      if (!referenced.has(key)) referenced.set(key, `${file}:${source.slice(0, match.index).split('\n').length}`);
    }
  }
  // a plural set is handed to the same call as an object, so its keys are
  // written as `one: 'key'` and never reach the t( matcher above
  for (const match of source.matchAll(/\b(?:zero|one|two|few|many|other)\s*:\s*['"]([^'"]+)['"]/g)) {
    const key = match[1];
    if (!keyShaped(key)) continue;
    if (!referenced.has(key)) {
      referenced.set(key, `${file}:${source.slice(0, match.index).split('\n').length}`);
    }
  }
  // the rest of the unresolved calls are mostly `t(item.labelKey)`: the key is
  // not in the call, it is on the record the call was handed. Those fields are
  // typed `string`, so a wrong key is not a type error either - this is the
  // only place it can be caught. 103 values are written this way today.
  for (const match of source.matchAll(/\b\w*[Kk]ey\s*:\s*(['"])([^'"]+)\1/g)) {
    const key = match[2];
    if (!keyShaped(key)) continue;
    if (!referenced.has(key)) {
      referenced.set(key, `${file}:${source.slice(0, match.index).split('\n').length}`);
    }
  }
}

const hasUnder = (keys, prefix) => [...keys].some((key) => key.startsWith(prefix));
const missing = [...referenced].filter(([key]) => !arKeys.has(key) || !enKeys.has(key));
const missingNamespaces = [...namespaces].filter(([prefix]) => !hasUnder(arKeys, prefix) || !hasUnder(enKeys, prefix));
const unresolved = [...dynamic.values()].reduce((total, count) => total + count, 0);

if (missing.length || missingNamespaces.length) {
  const lines = missing.map(([key, where]) => {
    const absent = [!arKeys.has(key) ? 'ar' : null, !enKeys.has(key) ? 'en' : null].filter(Boolean).join(' and ');
    return `  ${where}  ${key}  (missing in ${absent})`;
  });
  for (const [prefix, where] of missingNamespaces) {
    const absent = [!hasUnder(arKeys, prefix) ? 'ar' : null, !hasUnder(enKeys, prefix) ? 'en' : null].filter(Boolean).join(' and ');
    lines.push(`  ${where}  ${prefix}*  (nothing under this prefix in ${absent})`);
  }
  const total = missing.length + missingNamespaces.length;
  console.error(`i18n key check failed\n${total} key(s) referenced in code but not in the dictionaries:\n${lines.join('\n')}`);
  if (unresolved) console.error(`\n${unresolved} reference(s) are built at runtime and were not checked.`);
  process.exit(1);
}

console.log(
  `i18n keys OK: ${referenced.size} keys referenced in code, all present in both languages` +
    (namespaces.size ? `, and ${namespaces.size} namespace(s) built with a hole in the middle are present in both` : ''),
);
if (unresolved) {
  console.log(`${unresolved} reference(s) built at runtime, not statically checkable - so this covers the written keys, not every key on screen`);
}
